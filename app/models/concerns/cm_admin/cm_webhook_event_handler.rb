module CmAdmin
  module CmWebhookEventHandler
    extend ActiveSupport::Concern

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
    def perform_host_processing; end

    def process_postmark_event
      ProcessPostmarkWebhookJob.perform_now(payload)
    end
  end
end
