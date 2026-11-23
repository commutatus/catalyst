module Catalyst
  class PostmarkWebhooksController < WebhooksController
    before_action :validate_payload

    private

    def authenticate_webhook
      unless postmark.credentials_configured?
        head :not_found
        throw :abort
      end

      authenticate_or_request_with_http_basic do |u, p|
        postmark.authenticated?(u, p)
      end
    end

    def validate_payload
      return if postmark.valid_payload?

      head :bad_request
      throw :abort
    end

    def process_webhook
      if Catalyst.config.enable_webhook_processing
        super
      else
        PostmarkWebhookService.process(webhook_payload)
      end
    end

    def webhook_event_id
      postmark.event_id
    end

    def webhook_event_type
      postmark.event_type
    end

    def webhook_eventable
      postmark.eventable
    end

    def webhook_recipient
      postmark.recipient(webhook_eventable)
    end

    def webhook_payload
      postmark.payload
    end

    def find_existing_webhook_event
      postmark.find_existing_event(eventable: webhook_eventable)
    end

    def webhook_event_timestamp(payload = params)
      postmark.event_timestamp(payload)
    end

    def create_webhook_event
      postmark.create_event(eventable: webhook_eventable, recipient: webhook_recipient)
    end

    def postmark
      @postmark ||= Catalyst::Webhooks::Postmark.new(params)
    end
  end
end
