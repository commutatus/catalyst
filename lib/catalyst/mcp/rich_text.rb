module Catalyst
  module Mcp
    module RichText
      UPLOAD_SELECTOR = "action-text-attachment[signed-id], action-text-attachment[url]"

      class << self
        # The AI only holds file_upload_request signed_ids or public URLs, not Action Text
        # sgids, so those placeholders are swapped for real attachment nodes before saving.
        def with_attachments(html)
          return html unless html.is_a?(String) && html.include?("action-text-attachment")

          fragment = Nokogiri::HTML::DocumentFragment.parse(html)
          fragment.css(UPLOAD_SELECTOR).each { |node| node.replace(attachment_html(node)) }
          fragment.to_html
        end

        private

        def attachment_html(node)
          blob = blob_for(node)
          attributes = {caption: node["caption"]}.compact
          ::ActionText::Attachment.from_attachable(blob, attributes).to_html
        end

        def blob_for(node)
          if node["signed-id"].present?
            Upload.attachable("signed_id" => node["signed-id"])
          else
            file = Upload.attachable("url" => node["url"], "filename" => node["filename"])
            ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename, content_type: file.content_type)
          end
        end
      end
    end
  end
end
