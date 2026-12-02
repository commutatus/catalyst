module Catalyst
  module Customisation::WebhookEvent
    extend ActiveSupport::Concern

    def process!
      return if log_only?

      perform_processing
      update!(status: :processed, processed_at: Time.current, error_message: processing_note)
    rescue => e
      update!(status: :failed, error_message: e.message, processed_at: Time.current)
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
  end

  WebhookEventHandler = Customisation::WebhookEvent
end
