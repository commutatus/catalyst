module Catalyst
  module OmniChannel
    class InboundEmailProcessor
      MAX_ATTACHMENT_BYTES = 10.megabytes

      def initialize(payload)
        @payload = payload
      end

      def process
        inbound = adapter.normalize_inbound(@payload)
        return if inbound.provider_message_id.blank?
        return if Catalyst::Message.find_by(provider: :postmark, provider_message_id: inbound.provider_message_id)

        # Blob uploads are storage network I/O, so they happen before the
        # transaction opens; if it then fails, the unattached blobs are purged.
        extracted = ReplyExtractor.extract(inbound.body_text, inbound.body_html)
        inline_images = InlineImageHandler.new(inbound)
        body_html = sanitize(inline_images.rewrite(extracted.html))
        @uploaded_blobs = inline_images.blobs
        attachments = prepare_attachments(inbound, inline_images)

        conversation, message = ActiveRecord::Base.transaction do
          conversation = ConversationResolver.resolve_email(inbound) || create_conversation(inbound)
          message = create_message(conversation, inbound, extracted.text, body_html)
          create_attachments(message, attachments)
          conversation.register_inbound_message!
          [conversation, message]
        end
        Broadcasts.thread_updated(conversation, :email)
        Broadcasts.list_updated
        message
      rescue ActiveRecord::RecordNotUnique
        purge_uploaded_blobs
        nil
      rescue
        purge_uploaded_blobs
        raise
      end

      private

      def create_conversation(inbound)
        conversation = Catalyst::Conversation.create!(
          channel: :email,
          identifier: inbound.from,
          sender_identifier: Array(inbound.to).first,
          subject: inbound.subject,
          contact: ContactLinker.link_for(:email, inbound.from)
        )
        conversation.add_participants!([inbound.from] + Array(inbound.to))
        conversation
      end

      def create_message(conversation, inbound, body_text, body_html)
        conversation.ct_messages.create!(
          direction: :inbound,
          channel: :email,
          provider: :postmark,
          status: :received,
          subject: inbound.subject,
          body_text: body_text,
          body_html: body_html,
          from_identifier: inbound.from,
          to_identifiers: Array(inbound.to),
          provider_message_id: inbound.provider_message_id,
          metadata: build_metadata(inbound)
        )
      end

      def build_metadata(inbound)
        {
          "in_reply_to" => inbound.headers["in-reply-to"],
          "references" => inbound.headers["references"],
          "date" => @payload["Date"],
          "cc" => @payload["Cc"].to_s.split(",").map(&:strip).reject(&:blank?).presence
        }.compact
      end

      def prepare_attachments(inbound, inline_images)
        seen_checksums = Set.new
        inbound.attachments.filter_map do |attachment|
          content = inline_images.content_for(attachment[:content_id]) || decoded_content(attachment)
          next if content.blank?
          next unless seen_checksums.add?(Digest::MD5.base64digest(content))

          blob = inline_images.blob_for(attachment[:content_id]) ||
            BlobUploader.upload(content, attachment).tap { |uploaded| @uploaded_blobs << uploaded }
          {
            blob: blob,
            attributes: {
              media_type: Catalyst::MessageAttachment.media_type_for(attachment[:content_type]),
              disposition: inline_images.inline?(attachment[:content_id]) ? :inline : :attachment,
              filename: attachment[:filename],
              content_type: attachment[:content_type],
              byte_size: content.bytesize,
              content_id: attachment[:content_id].presence
            }
          }
        end
      end

      def create_attachments(message, attachments)
        attachments.each do |attachment|
          message.ct_message_attachments.create!(attachment[:attributes]).attachment.attach(attachment[:blob])
        end
      end

      def purge_uploaded_blobs
        Array(@uploaded_blobs).each(&:purge_later)
      end

      def decoded_content(attachment)
        content = Base64.decode64(attachment[:content].to_s)
        content.presence if content.bytesize <= MAX_ATTACHMENT_BYTES
      end

      def sanitize(html)
        return if html.blank?

        Rails::HTML4::Sanitizer.safe_list_sanitizer.new.sanitize(html)
      end

      def adapter
        @adapter ||= Catalyst::OmniChannel::ProviderRegistry.resolve(:postmark).new
      end
    end
  end
end
