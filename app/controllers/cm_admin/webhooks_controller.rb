module CmAdmin
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    def receive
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
      @webhook_event = find_existing_webhook_event || create_webhook_event
      return unless @webhook_event

      attach_webhook_payload unless @webhook_event.raw_payload.attached?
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
    def process_webhook_inline; end

    # Override in subclass to find an existing webhook event.
    # Host apps that pre-create events before calling external services
    # (e.g. embedding event.id in the callback URL) should override this
    # to return the pre-created event.
    # Returns CmWebhookEvent or nil.
    def find_existing_webhook_event
      nil
    end

    # Override in subclass to create a webhook event when one was not
    # pre-created before the external service call (e.g. Postmark).
    # Returns CmWebhookEvent or nil.
    def create_webhook_event
      nil
    end

    # Override in subclass to attach the incoming payload to the webhook event.
    # Called after the event is found or created and before it is marked received.
    def attach_webhook_payload
      return if @webhook_event.raw_payload.attached?

      @webhook_event.raw_payload.attach(
        io: StringIO.new(webhook_payload.to_json),
        filename: 'payload.json',
        content_type: 'application/json'
      )
    end

    def webhook_event_type
      params[:event_type]
    end

    def webhook_payload
      raise NotImplementedError,
            "#{self.class.name} must implement #webhook_payload to explicitly permit safe fields"
    end

    def webhook_event_id
      nil
    end

    def webhook_eventable
      nil
    end
  end
end
