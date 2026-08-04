class CmWebhookEvent < ApplicationRecord
  enum :status, { received: 0, processed: 1, failed: 2 }
  enum :cm_service, { postmark: 0 }

  include CmAdmin::CmWebhookEvent

  belongs_to :eventable, polymorphic: true, optional: true

  validates :payload, presence: true
  validate :exactly_one_service_present

  def display_name
    return "#{service_name} - #{id}" unless eventable.present?

    "#{eventable.class.name.underscore.humanize.titleize} - #{eventable.id}"
  end

  def service_name
    cm_service.present? ? cm_service.to_s : host_service.to_s.presence || 'unknown'
  end

  def display_service
    service_name.titleize
  end

  def cm_service?
    cm_service.present?
  end

  def host_service?
    host_service.present?
  end

  def process!
    perform_processing
    update!(status: :processed, processed_at: Time.current, error_message: nil)
  rescue StandardError => e
    update!(status: :failed, error_message: e.message, processed_at: Time.current)
  end

  def retry!
    update!(status: :received, error_message: nil, processed_at: nil)
    if defined?(ProcessWebhookEventJob)
      ProcessWebhookEventJob.perform_later(self)
    else
      Rails.logger.warn("ProcessWebhookEventJob not defined — webhook #{id} left in received state")
    end
  end

  def perform_processing
    if cm_service.present?
      public_send("process_#{cm_service}_event")
    elsif host_service.present?
      public_send("process_#{host_service}_event")
    else
      raise NotImplementedError, 'No service defined for this webhook event'
    end
  end

  def process_postmark_event
    ProcessPostmarkWebhookJob.perform_now(payload)
    return if eventable.present?

    email_log = CmEmailLog.find_by(message_id: event_id)
    update!(eventable: email_log) if email_log
  end

  scope :search_across, lambda { |query|
    where(
      'id::text ILIKE :q OR event_type ILIKE :q OR event_id ILIKE :q OR error_message ILIKE :q',
      q: "%#{query}%"
    )
  }

  scope :for_service, lambda { |service|
    scope = where(cm_service: service)
    scope = scope.or(where(host_service: service)) if respond_to?(:host_services)
    scope
  }

  scope :stale, lambda {
    received.where('created_at < ?', 24.hours.ago)
  }

  private

  def exactly_one_service_present
    services = [cm_service, host_service].compact
    if services.empty?
      errors.add(:base, 'Either cm_service or host_service must be present')
    elsif services.size > 1
      errors.add(:base, 'Only one of cm_service or host_service can be present')
    end
  end
end
