module Catalyst
  module OmniChannel
    module MediaAttachments
      MAX_MEDIA_BYTES = 50.megabytes

      def create_attachments(message, attachments)
        attachments.each_with_index do |attachment, index|
          content = adapter.download_media(attachment[:url])
          next if content.blank? || content.bytesize > MAX_MEDIA_BYTES

          row = message.ct_message_attachments.create!(
            media_type: Catalyst::MessageAttachment.media_type_for(attachment[:content_type]),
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
    end
  end
end
