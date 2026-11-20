module CmAdmin
  module OmniChannel
    class InboundGroupSmsProcessor
      MAX_MEDIA_BYTES = 10.megabytes

      def initialize(payload)
        @payload = payload
      end

      def process
        conversation = CtConversation.find_by(provider_conversation_sid: @payload["ConversationSid"])
        return if conversation.blank?

        provider_message_id = @payload["MessageSid"].presence
        return if provider_message_id.blank?
        return if CtMessage.exists?(provider: :twilio, provider_message_id: provider_message_id)

        author = @payload["Author"].presence
        return if author.blank? || echo_from_business?(conversation, author)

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
        create_attachments(message)
        conversation.register_inbound_message!
        Broadcasts.thread_updated(conversation, :sms)
        Broadcasts.list_updated
        message
      rescue ActiveRecord::RecordNotUnique
        nil
      end

      private

      # Messages the agent posted through the API are echoed back as
      # on-message-added with the same MessageSid (deduped by the exists?
      # check above). A second guard covers the window before the outbound
      # row has its SID saved: the echo's author is the business number the
      # thread has already sent from.
      def echo_from_business?(conversation, author)
        return true if CmAdmin.config.omni_channel.identity_allowed?(:sms, author)

        conversation.ct_messages.outbound.exists?(from_identifier: author)
      end

      def create_attachments(message)
        inbound_media.each_with_index do |attachment, index|
          content = adapter.download_media(attachment[:url])
          next if content.blank? || content.bytesize > MAX_MEDIA_BYTES

          row = message.ct_message_attachments.create!(
            media_type: CtMessageAttachment.media_type_for(attachment[:content_type]),
            disposition: :attachment,
            filename: attachment[:filename] || "media-#{index + 1}#{extension_for(attachment[:content_type])}",
            content_type: attachment[:content_type],
            byte_size: content.bytesize
          )
          row.attachment.attach(
            io: StringIO.new(content),
            filename: row.filename,
            content_type: attachment[:content_type]
          )
        end
      end

      def inbound_media
        count = @payload["NumMedia"].to_i
        Array(0...count).filter_map do |index|
          url = @payload["MediaUrl#{index}"]
          next if url.blank?

          {filename: nil, content_type: @payload["MediaContentType#{index}"], url: url}
        end
      end

      def extension_for(content_type)
        {
          "image/jpeg" => ".jpg", "image/png" => ".png", "image/gif" => ".gif", "image/webp" => ".webp",
          "video/mp4" => ".mp4", "audio/mpeg" => ".mp3", "audio/ogg" => ".ogg",
          "application/pdf" => ".pdf", "text/vcard" => ".vcf"
        }.fetch(content_type.to_s.split(";").first.to_s.strip, "")
      end

      def adapter
        @adapter ||= CmAdmin::OmniChannel::ProviderRegistry.resolve(:twilio).new
      end
    end
  end
end
