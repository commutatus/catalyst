module CmAdmin
  module CmWebhookEventHandler
    extend ActiveSupport::Concern

    def process!
      return if log_only?

      perform_processing
      update!(status: :processed, processed_at: Time.current, error_message: processing_note)
    rescue => e
      update!(status: :failed, error_message: e.message, processed_at: Time.current)
      # Re-raise so ProcessWebhookEventJob retries transient failures instead
      # of dropping the event; the row stays failed if all attempts exhaust.
      raise
    end

    def perform_processing
      perform_cm_processing
      perform_host_processing
    end

    def perform_cm_processing
      return unless cm_service.present?
      return unless respond_to?(:"process_#{cm_service}_event")

      public_send(:"process_#{cm_service}_event")
    end

    # Override in host app to add application-specific webhook processing.
    def perform_host_processing
    end

    def process_postmark_event
      PostmarkWebhookService.process(payload)
    end

    def process_postmark_inbound_event
      CmAdmin::OmniChannel::InboundEmailProcessor.new(payload).process
    end

    def process_twilio_event
      # Dispatch on the event type recorded by TwilioWebhooksController rather
      # than sniffing provider payload keys, so other SMS providers can reuse
      # the same event_type contract.
      if event_type == "SmsStatus"
        CmAdmin::OmniChannel::SyncSmsStatus.apply_payload!(payload)
      else
        CmAdmin::OmniChannel::InboundSmsProcessor.new(payload).process
      end
    end

    def process_twilio_conversations_event
      if event_type == "GroupMessageStatus"
        CmAdmin::OmniChannel::SyncSmsStatus.apply_payload!(payload)
      else
        CmAdmin::OmniChannel::InboundGroupSmsProcessor.new(payload).process
      end
    end
  end
end
