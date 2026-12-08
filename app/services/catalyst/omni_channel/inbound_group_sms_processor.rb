module Catalyst
  module OmniChannel
    class InboundGroupSmsProcessor
      include MediaAttachments

      def initialize(payload)
        @payload = payload
      end

      def process
        conversation = Catalyst::Conversation.find_by(provider_conversation_sid: @payload["ConversationSid"])
        return if conversation.blank?

        provider_message_id = @payload["MessageSid"].presence
        return if provider_message_id.blank?
        return if Catalyst::Message.exists?(provider: :twilio, provider_message_id: provider_message_id)

        author = @payload["Author"].presence
        return if author.blank? || echo_from_business?(conversation, author)

        media = fetch_media(inbound_media)
        message = ActiveRecord::Base.transaction do
          message = conversation.ct_messages.create!(
            direction: :inbound,
            channel: :sms,
            provider: :twilio,
            status: :received,
            body_text: @payload["Body"].presence,
            from_identifier: author,
            to_identifiers: [conversation.identifier],
            provider_message_id: provider_message_id,
            metadata: {"conversation_sid" => @payload["ConversationSid"]}.compact
          )
          create_attachments(message, media)
          conversation.register_inbound_message!
          message
        end
        Broadcasts.thread_updated(conversation, :sms)
        Broadcasts.list_updated
        message
      rescue ActiveRecord::RecordNotUnique
        nil
      end

      private

      # Messages the agent posted through the API are echoed back as
      # onMessageAdded with the same MessageSid (deduped by the exists?
      # check above). A second guard covers the window before the outbound
      # row has its SID saved: the echo's author is the business number the
      # thread has already sent from.
      def echo_from_business?(conversation, author)
        return true if Catalyst.config.omni_channel.identity_allowed?(:sms, author)

        conversation.ct_messages.outbound.exists?(from_identifier: author)
      end

      def inbound_media
        count = @payload["NumMedia"].to_i
        Array(0...count).filter_map do |index|
          url = @payload["MediaUrl#{index}"]
          next if url.blank?

          {filename: nil, content_type: @payload["MediaContentType#{index}"], url: url}
        end
      end

      def adapter
        @adapter ||= Catalyst::OmniChannel::ProviderRegistry.resolve(:twilio).new
      end
    end
  end
end
