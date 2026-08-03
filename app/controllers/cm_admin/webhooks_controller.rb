module CmAdmin
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    def create
      log_webhook
      @webhook_event&.process!
      head :ok
    rescue StandardError
      head :internal_server_error
    end

    private

    def log_webhook
      return unless CmAdmin.config.enable_webhook_logging

      @webhook_event = ::CmWebhookEvent.create!(
        cm_service: webhook_cm_service,
        event_type: webhook_event_type,
        payload: webhook_payload,
        event_id: webhook_event_id,
        eventable: webhook_eventable,
        status: :received
      )
    rescue StandardError => e
      Rails.logger.error("Failed to log webhook: #{e.class} #{e.message}")
      Airbrake.notify(e, context: { message: 'Failed to log webhook' }) if defined?(Airbrake)
    end

    def webhook_cm_service
      raise NotImplementedError, 'Override webhook_cm_service in subclass'
    end

    def webhook_event_type
      params[:event_type]
    end

    def webhook_payload
      params.permit!.to_h
    end

    def webhook_event_id
      nil
    end

    def webhook_eventable
      nil
    end
  end
end
