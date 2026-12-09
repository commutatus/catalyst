module Catalyst
  class TwilioWebhooksController < WebhooksController
    include TwilioWebhookParams

    INBOUND_EVENT = "InboundSms"
    STATUS_EVENT = "SmsStatus"

    private

    def authenticate_webhook
      return if twilio_adapter.webhook_authentic?(request)

      head :forbidden
    end

    def process_webhook
      if Catalyst.config.enable_webhook_processing
        super
      elsif status_callback?
        Catalyst::OmniChannel::SyncSmsStatus.apply_payload!(webhook_payload)
      else
        Catalyst::OmniChannel::InboundSmsProcessor.new(webhook_payload).process
      end
    end

    def create_webhook_event
      ::Catalyst::WebhookEvent.create!(
        ct_service: :twilio,
        event_type: webhook_event_type,
        event_id: webhook_event_id,
        status: :created
      )
    end

    def find_existing_webhook_event
      ::Catalyst::WebhookEvent.find_by(ct_service: :twilio, event_id: webhook_event_id, event_type: webhook_event_type)
    end

    def webhook_event_id
      # Twilio sends several status callbacks per message (queued/sent/delivered/failed);
      # each must be its own dedupe unit or later transitions get dropped.
      sid = params[:MessageSid] || params[:SmsSid]
      status_callback? ? "#{sid}-#{params[:MessageStatus]}" : sid
    end

    def webhook_event_type
      status_callback? ? STATUS_EVENT : INBOUND_EVENT
    end

    def webhook_payload
      params.permit(:MessageSid, :SmsMessageSid, :SmsSid, :AccountSid, :MessagingServiceSid,
        :From, :To, :Body, :NumMedia, :SmsStatus, :MessageStatus, :ErrorCode, :ErrorMessage,
        :ApiVersion, :ProfileName, :FromCountry, :FromCity, :FromState, :FromZip,
        :ToCountry, :ToCity, :ToState, :ToZip, *twilio_media_keys).to_h
    end

    def status_callback?
      params[:MessageStatus].present?
    end
  end
end
