module Catalyst
  class TwilioConversationsWebhooksController < WebhooksController
    include TwilioWebhookParams

    INBOUND_EVENT = "GroupMessage"
    STATUS_EVENT = "GroupMessageStatus"

    private

    def authenticate_webhook
      return if twilio_adapter.webhook_authentic?(request, webhook_path: "twilio_conversations")

      head :forbidden
    end

    def process_webhook
      if Catalyst.config.enable_webhook_processing
        super
      elsif status_event?
        Catalyst::OmniChannel::SyncSmsStatus.apply_payload!(webhook_payload)
      else
        Catalyst::OmniChannel::InboundGroupSmsProcessor.new(webhook_payload).process
      end
    end

    def create_webhook_event
      ::Catalyst::WebhookEvent.create!(
        ct_service: :twilio_conversations,
        event_type: webhook_event_type,
        event_id: webhook_event_id,
        status: :created
      )
    end

    def find_existing_webhook_event
      ::Catalyst::WebhookEvent.find_by(ct_service: :twilio_conversations, event_id: webhook_event_id, event_type: webhook_event_type)
    end

    def webhook_event_id
      status_event? ? "#{params[:MessageSid]}-#{status_token}" : params[:MessageSid]
    end

    def webhook_event_type
      status_event? ? STATUS_EVENT : INBOUND_EVENT
    end

    def webhook_payload
      params.permit(:EventType, :ConversationSid, :MessageSid, :ParticipantSid, :Author, :Body,
        :NumMedia, :MessageStatus, :Status, :Delivery, :MessageDelivery, :ErrorCode, :ErrorMessage,
        *twilio_media_keys).to_h
    end

    def status_event?
      params[:EventType].in?(%w[onMessageUpdated onDeliveryUpdated])
    end

    def status_token
      Catalyst::OmniChannel::SyncSmsStatus.status_from_payload(webhook_payload).presence || "updated"
    end
  end
end
