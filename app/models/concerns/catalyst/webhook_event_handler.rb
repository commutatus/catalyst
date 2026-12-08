module Catalyst
  module WebhookEventHandler
    extend ActiveSupport::Concern

    OMNI_CHANNEL_SERVICES = %w[postmark_inbound twilio twilio_conversations].freeze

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

    # Override in host app to add application-specific webhook processing.
    def perform_host_processing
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
  end
end
