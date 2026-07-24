module CmAdmin
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    def create
      log_webhook
      process_webhook
      @webhook_log&.update!(status: :processed, processed_at: Time.current)
      head :ok
    rescue StandardError => e
      @webhook_log&.update!(status: :failed, error_message: e.message, processed_at: Time.current)
      head :internal_server_error
    end

    private

    def log_webhook
      return unless CmAdmin.config.enable_webhook_logging

      @webhook_log = CmWebhookLog.create!(
        source: webhook_source,
        event_type: webhook_event_type,
        payload: webhook_payload,
        external_id: webhook_external_id,
        status: :received
      )
    rescue StandardError => e
      Airbrake.notify(e, context: { message: 'Failed to log webhook' })
    end

    def webhook_source
      raise NotImplementedError, 'Override webhook_source in subclass'
    end

    def webhook_event_type
      params[:event_type]
    end

    def webhook_payload
      params.permit!.to_h
    end

    def webhook_external_id
      nil
    end

    def process_webhook
      raise NotImplementedError, 'Override process_webhook in subclass'
    end
  end
end
