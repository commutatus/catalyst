module Catalyst
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    rate_limit to: 1_000, within: 1.minute

    before_action :authenticate_webhook

    def receive
      log_webhook if Catalyst.config.enable_webhook_processing
      process_webhook
      webhook_success_response
    rescue => e
      Rails.logger.error("Webhook processing failed: #{e.class} #{e.message}")
      Catalyst.report_error(e, message: "Webhook processing failed")
      webhook_error_response(e)
    end

    private

    # Override in subclass to authenticate the incoming webhook
    # (e.g. HTTP Basic credentials, HMAC signature verification).
    # Runs before the webhook is logged or processed, so
    # unauthenticated requests never create Catalyst::WebhookEvent records.
    # Render a response to reject the request.
    def authenticate_webhook
    end

    def log_webhook
      @webhook_event = find_existing_webhook_event || create_webhook_event
      return unless @webhook_event

      result = Catalyst::Webhooks::EventRecorder.call(event: @webhook_event, attach_payload: -> { attach_webhook_payload })
      @should_process_webhook = result[:should_process]
    rescue ActiveRecord::RecordNotUnique
      # Two concurrent deliveries of the same event can both pass the
      # find-then-create; the dedupe unique index makes the loser re-read.
      @webhook_event = find_existing_webhook_event
      return unless @webhook_event

      result = Catalyst::Webhooks::EventRecorder.call(event: @webhook_event, attach_payload: -> { attach_webhook_payload })
      @should_process_webhook = result[:should_process]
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

      Catalyst::Webhooks::Processor.call(event: @webhook_event)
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
    # Returns Catalyst::WebhookEvent or nil.
    def find_existing_webhook_event
      nil
    end

    # Override in subclass to create a webhook event when one was not
    # pre-created before the external service call (e.g. Postmark).
    # Returns Catalyst::WebhookEvent or nil.
    def create_webhook_event
      nil
    end

    # Override in subclass to attach the incoming payload to the webhook event.
    # Called after the event is found or created and before it is marked received.
    def attach_webhook_payload
      Catalyst::Webhooks::PayloadAttachment.call(event: @webhook_event, payload: webhook_payload)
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
