module CmAdmin
  module OmniChannel
    # Uploads inline (content-id) email attachments to ActiveStorage and
    # rewrites cid: references in the HTML body to their blob URLs.
    class InlineImageHandler
      MAX_INLINE_BYTES = 10.megabytes

      def initialize(inbound)
        @inbound = inbound
        @blobs = {}
        @referenced_ids = []
      end

      def rewrite(html)
        upload_inline_blobs
        @blobs.reduce(html.to_s) do |acc, (content_id, blob)|
          next acc unless acc.include?("cid:#{content_id}")

          @referenced_ids << content_id
          acc.gsub("cid:#{content_id}", CmAdmin::Utils.inline_blob_path(blob))
        end
      end

      def inline?(content_id)
        @referenced_ids.include?(content_id)
      end

      def blob_for(content_id)
        @blobs[content_id]
      end

      private

      def upload_inline_blobs
        @inbound.attachments.select { |a| a[:content_id].present? }.each do |attachment|
          content = Base64.decode64(attachment[:content].to_s)
          next if content.blank? || content.bytesize > MAX_INLINE_BYTES

          @blobs[attachment[:content_id]] = upload_blob(content, attachment)
        end
      end

      def upload_blob(content, attachment)
        ActiveStorage::Blob.create_and_upload!(io: StringIO.new(content),
          filename: attachment[:filename].to_s, content_type: attachment[:content_type])
      end
    end
  end
end
