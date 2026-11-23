module CmAdmin
  class TwilioConversationsWebhooksController < WebhooksController
    INBOUND_EVENT = "GroupMessage"
    STATUS_EVENT = "GroupMessageStatus"

    private

    def authenticate_webhook
      return if adapter.webhook_authentic?(request, webhook_path: "twilio_conversations")

      head :forbidden
    end

    def process_webhook
      if CmAdmin.config.enable_webhook_processing
        super
      elsif status_event?
        CmAdmin::OmniChannel::SyncSmsStatus.apply_payload!(webhook_payload)
      else
        CmAdmin::OmniChannel::InboundGroupSmsProcessor.new(webhook_payload).process
      end
    end

    def create_webhook_event
      ::CmWebhookEvent.create!(
        cm_service: :twilio_conversations,
        event_type: webhook_event_type,
        event_id: webhook_event_id,
        status: :created
      )
    end

    def find_existing_webhook_event
      ::CmWebhookEvent.find_by(cm_service: :twilio_conversations, event_id: webhook_event_id, event_type: webhook_event_type)
    end

    def webhook_event_id
      status_event? ? "#{params[:MessageSid]}-#{status_token}" : params[:MessageSid]
    end

    def webhook_event_type
      status_event? ? STATUS_EVENT : INBOUND_EVENT
    end

    def webhook_payload
      media_keys = Array(0..9).flat_map { |index| [:"MediaUrl#{index}", :"MediaContentType#{index}"] }
      params.permit(:EventType, :ConversationSid, :MessageSid, :ParticipantSid, :Author, :Body,
        :NumMedia, :MessageStatus, :Status, :Delivery, :MessageDelivery, :ErrorCode, :ErrorMessage,
        *media_keys).to_h
    end

    def status_event?
      params[:EventType].in?(%w[onMessageUpdated onDeliveryUpdated])
    end

    def status_token
      CmAdmin::OmniChannel::SyncSmsStatus.status_from_payload(webhook_payload).presence || "updated"
    end

    def adapter
      @adapter ||= CmAdmin::OmniChannel::ProviderRegistry.resolve(:twilio).new
    end
  end
end
