class CmWebhookEvent < ApplicationRecord
  enum :status, { created: 0, received: 1, processed: 2, failed: 3 }
  enum :cm_service, { postmark: 0 }

  include CmAdmin::CmWebhookEvent

  has_one_attached :raw_payload

  attr_accessor :processing_note

  belongs_to :eventable, polymorphic: true, optional: true

  validates :event_type, presence: true

  scope :search_across, lambda { |query|
    where(
      'id::text ILIKE :q OR event_type ILIKE :q OR event_id ILIKE :q OR error_message ILIKE :q',
      q: "%#{query}%"
    )
  }

  scope :for_service, lambda { |service|
    query = where(cm_service: service)
    query = query.or(where(host_service: service)) if defined_enums.key?('host_service')
    query
  }

  def payload
    @payload ||= begin
      return {} unless raw_payload.attached?

      JSON.parse(raw_payload.download).with_indifferent_access
    rescue JSON::ParserError
      {}
    end
  end

  def display_name
    return "#{service_name} - #{id}" unless eventable.present?

    "#{eventable.class.name.underscore.humanize.titleize} - #{eventable.id}"
  end

  def service_name
    return cm_service.to_s if cm_service.present?
    return 'unknown' if host_service.blank?

    host_service_enum_defined? ? host_service.to_s : "host_service_#{host_service}"
  end

  def display_service
    service_name.titleize
  end

  def host_service_enum_defined?
    defined_enums.key?('host_service')
  end

  def host_service_name
    return nil if host_service.blank?

    host_service_enum_defined? ? host_service.to_s : "host_service_#{host_service}"
  end

  def log_only?
    cm_service.blank? && host_service.blank?
  end

  def process!
    return if log_only?

    perform_processing
    update!(status: :processed, processed_at: Time.current, error_message: processing_note)
  rescue StandardError => e
    update!(status: :failed, error_message: e.message, processed_at: Time.current)
  end

  def perform_processing
    perform_cm_processing
    perform_host_processing
  end

  def perform_cm_processing
    return unless cm_service.present?
    return unless respond_to?("process_#{cm_service}_event")

    public_send("process_#{cm_service}_event")
  end

  # Override in host app to add application-specific webhook processing.
  def perform_host_processing
  end

  def process_postmark_event
    ProcessPostmarkWebhookJob.perform_now(payload)
  end
end
