class CmWebhookEvent < ApplicationRecord
  enum :status, { received: 0, processed: 1, failed: 2 }
  enum :cm_service, { postmark: 0 }

  include CmAdmin::CmWebhookEvent

  belongs_to :eventable, polymorphic: true, optional: true

  validates :payload, presence: true
  validates :event_type, presence: true

  scope :search_across, lambda { |query|
    where(
      'id::text ILIKE :q OR event_type ILIKE :q OR event_id ILIKE :q OR error_message ILIKE :q',
      q: "%#{query}%"
    )
  }

  scope :for_cm_service, ->(service) { where(cm_service: service) }

  scope :for_host_service, lambda { |service|
    return none unless defined_enums.key?('host_service')

    where(host_service: service)
  }

  scope :for_service, lambda { |service|
    for_cm_service(service).or(for_host_service(service))
  }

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
    perform_processing
    update!(status: :processed, processed_at: Time.current, error_message: nil)
  rescue StandardError => e
    update!(status: :failed, error_message: e.message, processed_at: Time.current)
  end

  def perform_processing
    return if log_only?

    if cm_service.present? && respond_to?("process_#{cm_service}_event")
      public_send("process_#{cm_service}_event")
    elsif host_service.present? && respond_to?("process_#{host_service_name}_event")
      public_send("process_#{host_service_name}_event")
    end
  end

  def process_postmark_event
    ProcessPostmarkWebhookJob.perform_now(payload)
  end
end
