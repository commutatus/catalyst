class Catalyst::WebhookEvent < ApplicationRecord
  self.table_name = "ct_webhook_events"

  enum :status, {created: 0, received: 1, processed: 2, failed: 3}
  enum :ct_service, {postmark: 0, postmark_inbound: 1, twilio: 2, twilio_conversations: 3}

  OMNI_CHANNEL_SERVICES = %w[postmark_inbound twilio twilio_conversations].freeze

  include Catalyst::Admin::WebhookEvent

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
    query = where(ct_service: service)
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

    Catalyst.config.user_class.to_s.constantize.find_by(email: email)
  rescue => e
    Catalyst.report_error(e, message: "Catalyst::WebhookEvent.resolve_recipient failed")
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
    return ct_service.to_s if ct_service.present?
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
    ct_service.blank? && host_service.blank?
  end

  def process!
    return if log_only?

    perform_processing
    update!(status: :processed, processed_at: Time.current, error_message: processing_note)
  rescue => e
    update!(status: :failed, error_message: e.message, processed_at: Time.current)
    # Re-raise so ProcessWebhookEventJob retries transient failures instead
    # of dropping the event; the row stays failed if all attempts exhaust.
    # Limited to omni-channel events: other services (and host processing
    # hooked onto them) were never retried and may not be idempotent.
    raise if retry_on_failure?
  end

  def retry_on_failure?
    OMNI_CHANNEL_SERVICES.include?(ct_service.to_s)
  end

  def perform_processing
    perform_ct_processing
    perform_host_processing
  end

  def perform_ct_processing
    return unless ct_service.present?
    return unless respond_to?(:"process_#{ct_service}_event")

    public_send(:"process_#{ct_service}_event")
  end

  def process_postmark_event
    PostmarkWebhookService.process(payload)
  end

  def process_postmark_inbound_event
    Catalyst::OmniChannel::InboundEmailProcessor.new(payload).process
  end

  def process_twilio_event
    # Dispatch on the event type recorded by TwilioWebhooksController rather
    # than sniffing provider payload keys, so other SMS providers can reuse
    # the same event_type contract.
    if event_type == "SmsStatus"
      Catalyst::OmniChannel::SyncSmsStatus.apply_payload!(payload)
    else
      Catalyst::OmniChannel::InboundSmsProcessor.new(payload).process
    end
  end

  def process_twilio_conversations_event
    if event_type == "GroupMessageStatus"
      Catalyst::OmniChannel::SyncSmsStatus.apply_payload!(payload)
    else
      Catalyst::OmniChannel::InboundGroupSmsProcessor.new(payload).process
    end
  end

  private

  def assign_uuid
    self.uuid ||= SecureRandom.uuid
  end

  include Catalyst::Customisation::WebhookEvent
end
