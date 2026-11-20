class CmWebhookEvent < ApplicationRecord
  enum :status, {created: 0, received: 1, processed: 2, failed: 3}
  enum :cm_service, {postmark: 0, postmark_inbound: 1, twilio: 2, twilio_conversations: 3}

  include CmAdmin::CmWebhookEvent
  include CmAdmin::CmWebhookEventHandler

  has_one_attached :raw_payload

  attr_accessor :processing_note

  belongs_to :eventable, polymorphic: true, optional: true
  belongs_to :recipient, polymorphic: true, optional: true

  before_create :assign_uuid

  validates :event_type, presence: true

  scope :search_across, lambda { |query|
    where(
      "id::text ILIKE :q OR uuid ILIKE :q OR event_type ILIKE :q OR event_id ILIKE :q OR error_message ILIKE :q",
      q: "%#{query}%"
    )
  }

  scope :for_service, lambda { |service, _condition = nil|
    query = where(cm_service: service)
    query = query.or(where(host_service: service)) if defined_enums.key?("host_service")
    query
  }

  def payload
    return {} unless raw_payload.attached?

    @payload ||= JSON.parse(raw_payload.download).with_indifferent_access
  rescue JSON::ParserError
    {}
  end

  def self.recipient_email_from(payload)
    (payload["Recipient"] || payload["Email"]).to_s.downcase
  end

  def self.resolve_recipient(email_log, payload)
    email = recipient_email_from(payload)
    return if email.blank?

    record = email_log.record
    return record if record.respond_to?(:email) && record.email.to_s.downcase == email
    return unless to_recipient?(email_log, email)

    CmAdmin.config.user_class.to_s.constantize.find_by(email: email)
  rescue => e
    Airbrake.notify(e, context: {message: "CmWebhookEvent.resolve_recipient failed"}) if defined?(Airbrake)
    nil
  end

  def self.to_recipient?(email_log, email)
    email_log.recipients.any? do |recipient|
      recipient.recipient_type == "TO" && recipient.email.to_s.downcase == email
    end
  end

  def recipient_email
    self.class.recipient_email_from(payload)
  end

  def display_name
    return "#{service_name} - #{id}" unless eventable.present?

    "#{eventable.class.name.underscore.humanize.titleize} - #{eventable.id}"
  end

  def service_name
    return cm_service.to_s if cm_service.present?
    return "unknown" if host_service.blank?

    host_service_enum_defined? ? host_service.to_s : "host_service_#{host_service}"
  end

  def display_service
    service_name.titleize
  end

  def host_service_enum_defined?
    self.class.defined_enums.key?("host_service")
  end

  def host_service_name
    return nil if host_service.blank?

    host_service_enum_defined? ? host_service.to_s : "host_service_#{host_service}"
  end

  def log_only?
    cm_service.blank? && host_service.blank?
  end

  private

  def assign_uuid
    self.uuid ||= SecureRandom.uuid
  end
end
