module CmAdmin
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    def create
      if CmAdmin.config.enable_webhook_logging
        log_webhook
        process_webhook_event
      else
        process_webhook_inline
      end
      head :ok
    rescue StandardError => e
      Rails.logger.error("Webhook processing failed: #{e.class} #{e.message}")
      Airbrake.notify(e, context: { message: 'Webhook processing failed' }) if defined?(Airbrake)
      head :internal_server_error
    end

    private

    def log_webhook
      @webhook_event = find_existing_webhook_event
      return unless @webhook_event
      return if @webhook_event.received?

      @webhook_event.update!(status: :received)
    end

    def process_webhook_event
      return unless @webhook_event
      return if @webhook_event.log_only?

      ProcessWebhookEventJob.perform_later(@webhook_event.id)
    end

    # Override in subclass to process webhooks without logging when
    # enable_webhook_logging is disabled.
    def process_webhook_inline
    end

    # Override in subclass to find an existing webhook event.
    # Host apps that pre-create events before calling external services
    # (e.g. embedding event.id in the callback URL) should override this
    # to return the pre-created event.
    # Returns CmWebhookEvent or nil.
    def find_existing_webhook_event
      nil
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
