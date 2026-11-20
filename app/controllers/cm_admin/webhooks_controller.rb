module CmAdmin
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    before_action :authenticate_webhook

    def receive
      log_webhook if CmAdmin.config.enable_webhook_processing
      process_webhook
      webhook_success_response
    rescue => e
      Rails.logger.error("Webhook processing failed: #{e.class} #{e.message}")
      Airbrake.notify(e, context: {message: "Webhook processing failed"}) if defined?(Airbrake)
      webhook_error_response(e)
    end

    private

    # Override in subclass to authenticate the incoming webhook
    # (e.g. HTTP Basic credentials, HMAC signature verification).
    # Runs before the webhook is logged or processed, so
    # unauthenticated requests never create CmWebhookEvent records.
    # Render a response to reject the request.
    def authenticate_webhook
    end

    def log_webhook
      @webhook_event = find_existing_webhook_event || create_webhook_event
      return unless @webhook_event

      attach_webhook_payload unless @webhook_event.raw_payload.attached?
      return if @webhook_event.received? || @webhook_event.processed?

      @webhook_event.update!(status: :received)
      @should_process_webhook = true
    rescue ActiveRecord::RecordNotUnique
      # Two concurrent deliveries of the same event can both pass the
      # find-then-create; the dedupe unique index makes the loser re-read.
      @webhook_event = find_existing_webhook_event
      return unless @webhook_event

      attach_webhook_payload unless @webhook_event.raw_payload.attached?
      @should_process_webhook = !@webhook_event.received? && !@webhook_event.processed?
    end

    # Override in subclass to customise how the webhook is processed.
    # Called after authentication and after the event is logged (when
    # enable_webhook_processing is on). The default implementation
    # enqueues ProcessWebhookEventJob for the logged event, so call
    # super to keep async processing. When logging is disabled no
    # event record exists — override to process webhook_payload
    # synchronously instead.
    def process_webhook
      return unless @should_process_webhook
      return if @webhook_event.log_only?

      ProcessWebhookEventJob.perform_later(@webhook_event.id)
    end

    # Override in subclass to customise the response sent when the
    # webhook was received successfully.
    def webhook_success_response
      head :ok
    end

    # Override in subclass to customise the response sent when
    # webhook processing raises an error.
    def webhook_error_response(_error)
      head :internal_server_error
    end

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
        filename: "payload.json",
        content_type: "application/json"
      )
    end

    # Override in subclass to return the webhook event type.
    # Defaults to params[:event_type].
    def webhook_event_type
      params[:event_type]
    end

    # Override in subclass to return the permitted webhook payload.
    def webhook_payload
      raise NotImplementedError,
        "#{self.class.name} must implement #webhook_payload to explicitly permit safe fields"
    end

    # Override in subclass to return the external event ID used for
    # deduplication. Defaults to nil.
    def webhook_event_id
      nil
    end

    # Override in subclass to return the record associated with the
    # webhook, stored on the polymorphic eventable. Defaults to nil.
    def webhook_eventable
      nil
    end
  end
end
