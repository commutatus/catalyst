module Catalyst
  module OmniChannel
    class InboundSmsProcessor
      include MediaAttachments

      def initialize(payload)
        @payload = payload
      end

      def process
        inbound = adapter.normalize_inbound(@payload)
        return if inbound.provider_message_id.blank?
        return if Catalyst::Message.find_by(provider: :twilio, provider_message_id: inbound.provider_message_id)

        media = fetch_media(inbound.attachments)
        conversation, message = ActiveRecord::Base.transaction do
          conversation = ConversationResolver.resolve_sms(inbound) || create_conversation(inbound)
          message = create_message(conversation, inbound, media)
          conversation.register_inbound_message!
          [conversation, message]
        end
        Broadcasts.thread_updated(conversation, :sms)
        Broadcasts.list_updated
        message
      rescue ActiveRecord::RecordNotUnique
        nil
      end

      private

      def create_conversation(inbound)
        conversation = Catalyst::Conversation.create!(
          channel: :sms,
          identifier: inbound.from,
          sender_identifier: Array(inbound.to).first,
          contact: ContactLinker.link_for(:sms, inbound.from)
        )
        conversation.add_participants!([inbound.from] + Array(inbound.to))
        conversation
      end

      def create_message(conversation, inbound, media)
        message = conversation.ct_messages.create!(
          direction: :inbound,
          channel: :sms,
          provider: :twilio,
          status: :received,
          body_text: inbound.body_text,
          from_identifier: inbound.from,
          to_identifiers: Array(inbound.to),
          provider_message_id: inbound.provider_message_id
        )
        create_attachments(message, media)
        message
      end

      def adapter
        @adapter ||= Catalyst::OmniChannel::ProviderRegistry.resolve(:twilio).new
      end
    end
  end
end
