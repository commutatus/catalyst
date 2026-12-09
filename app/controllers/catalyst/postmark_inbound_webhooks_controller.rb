module Catalyst
  class PostmarkInboundWebhooksController < WebhooksController
    private

    def authenticate_webhook
      return if adapter.webhook_authentic?(request)

      head :forbidden
    end

    def process_webhook
      if Catalyst.config.enable_webhook_processing
        super
      else
        Catalyst::OmniChannel::InboundEmailProcessor.new(webhook_payload).process
      end
    end

    def create_webhook_event
      ::Catalyst::WebhookEvent.create!(
        ct_service: :postmark_inbound,
        event_type: webhook_event_type,
        event_id: webhook_event_id,
        status: :created
      )
    end

    def find_existing_webhook_event
      ::Catalyst::WebhookEvent.find_by(ct_service: :postmark_inbound, event_id: webhook_event_id)
    end

    def webhook_event_id
      params[:MessageID]
    end

    def webhook_event_type
      "InboundEmail"
    end

    def webhook_payload
      params.permit(
        :MessageID, :From, :FromName, :To, :Cc, :Bcc, :Subject, :TextBody, :HtmlBody,
        :Date, :MailboxHash, :Tag, :OriginalRecipient, :StrippedTextReply,
        FromFull: [:Mailbox, :Name, :Domain, :MailboxHash],
        ToFull: [:Mailbox, :Name, :Domain, :MailboxHash],
        CcFull: [:Mailbox, :Name, :Domain, :MailboxHash],
        Headers: [:Name, :Value],
        Attachments: [:Name, :Content, :ContentType, :ContentID, :ContentLength]
      ).to_h
    end

    def adapter
      @adapter ||= Catalyst::OmniChannel::ProviderRegistry.resolve(:postmark).new
    end
  end
end
