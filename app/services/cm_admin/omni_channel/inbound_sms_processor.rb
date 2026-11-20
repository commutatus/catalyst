module CmAdmin
  module OmniChannel
    class InboundSmsProcessor
      MAX_MEDIA_BYTES = 10.megabytes

      def initialize(payload)
        @payload = payload
      end

      def process
        inbound = adapter.normalize_inbound(@payload)
        return if inbound.provider_message_id.blank?
        return if CtMessage.find_by(provider: :twilio, provider_message_id: inbound.provider_message_id)

        conversation = ConversationResolver.resolve_sms(inbound) || create_conversation(inbound)
        message = create_message(conversation, inbound)
        conversation.register_inbound_message!
        Broadcasts.thread_updated(conversation, :sms)
        Broadcasts.list_updated
        message
      rescue ActiveRecord::RecordNotUnique
        nil
      end

      private

      def create_conversation(inbound)
        conversation = CtConversation.create!(
          channel: :sms,
          identifier: inbound.from,
          sender_identifier: Array(inbound.to).first,
          contact: ContactLinker.link_for(:sms, inbound.from)
        )
        add_participants(conversation, [inbound.from] + Array(inbound.to))
        conversation
      end

      def add_participants(conversation, identifiers)
        identifiers.map { |identifier| identifier.to_s.strip }.reject(&:blank?).uniq.each do |identifier|
          conversation.ct_conversation_participants.create_or_find_by!(identifier: identifier)
        end
      end

      def create_message(conversation, inbound)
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
        create_attachments(message, inbound)
        message
      end

      def create_attachments(message, inbound)
        inbound.attachments.each_with_index do |attachment, index|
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
