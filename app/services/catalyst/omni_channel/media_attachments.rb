module Catalyst
  module OmniChannel
    module MediaAttachments
      MAX_MEDIA_BYTES = 50.megabytes

      # Call before opening a transaction: downloads are network I/O.
      def fetch_media(attachments)
        attachments.each_with_index.filter_map do |attachment, index|
          content = adapter.download_media(attachment[:url])
          next if content.blank? || content.bytesize > MAX_MEDIA_BYTES

          attachment.merge(content: content,
            filename: attachment[:filename] || "media-#{index + 1}#{extension_for(attachment[:content_type])}")
        end
      end

      # Safe inside a transaction: ActiveStorage uploads io attachments after commit.
      def create_attachments(message, media)
        media.each do |item|
          row = message.ct_message_attachments.create!(
            media_type: Catalyst::MessageAttachment.media_type_for(item[:content_type]),
            disposition: :attachment,
            filename: item[:filename],
            content_type: item[:content_type],
            byte_size: item[:content].bytesize
          )
          row.attachment.attach(
            io: StringIO.new(item[:content]),
            filename: row.filename,
            content_type: item[:content_type]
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
