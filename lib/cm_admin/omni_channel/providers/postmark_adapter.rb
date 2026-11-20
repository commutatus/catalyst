module CmAdmin
  module OmniChannel
    module Providers
      class PostmarkAdapter < Base
        def send_message(message)
          metadata = message.metadata || {}
          from_name, from_address = split_from(message.from_identifier)
          message_id_header = metadata["message_id_header"] || generate_message_id_header(message, from_address)
          message.update!(metadata: metadata.merge("message_id_header" => message_id_header))
          html, inline_attachments = emailize_inline_images(message)
          CmAdmin.send_email(
            to: Array(message.to_identifiers),
            cc: Array(metadata["cc"]).presence,
            bcc: Array(metadata["bcc"]).presence,
            subject: message.subject,
            body: html.presence || message.body_text,
            from: from_address,
            from_name: from_name,
            reply_to: inbound_reply_to_address,
            message_id: message_id_header,
            in_reply_to: metadata["in_reply_to"],
            references: metadata["references"],
            attachments: attachment_params(message) + inline_attachments,
            ct_message_id: message.id
          )
        end

        def normalize_inbound(payload)
          InboundMessage.new(
            provider_message_id: payload["MessageID"],
            from: extract_address(payload["From"]),
            to: split_addresses(payload["To"]),
            subject: payload["Subject"],
            body_text: payload["StrippedTextReply"].presence || payload["TextBody"],
            body_html: payload["HtmlBody"],
            attachments: Array(payload["Attachments"]).map do |attachment|
              {
                filename: attachment["Name"],
                content_type: attachment["ContentType"],
                content: attachment["Content"],
                content_id: attachment["ContentID"],
                byte_size: attachment["ContentLength"]
              }
            end,
            headers: header_map(payload),
            raw: payload
          )
        end

        def webhook_authentic?(request)
          username = Rails.application.credentials.dig(:postmark, :webhook_username)
          password = Rails.application.credentials.dig(:postmark, :webhook_password)
          return false if username.blank? || password.blank?

          request_user, request_password = ActionController::HttpAuthentication::Basic.user_name_and_password(request)
          ActiveSupport::SecurityUtils.secure_compare(request_user.to_s, username.to_s) &&
            ActiveSupport::SecurityUtils.secure_compare(request_password.to_s, password.to_s)
        end

        private

        def inbound_reply_to_address
          CmAdmin.config.omni_channel.reply_to_address ||
            Rails.application.credentials.dig(:postmark, :inbound_hash)&.then { |hash| "#{hash}@inbound.postmarkapp.com" }
        end

        def attachment_params(message)
          message.ct_message_attachments.filter_map do |attachment|
            next unless attachment.downloaded?

            {filename: attachment.filename, file_content: Base64.strict_encode64(attachment.attachment.download)}
          end
        end

        def emailize_inline_images(message)
          html = message.body_html.to_s.dup
          inline = []
          html.gsub!(/<img[^>]*src="([^"]*\/rails\/active_storage\/blobs\/[^"]*)"[^>]*>/) do
            img = Regexp.last_match(0)
            blob = blob_from_url(Regexp.last_match(1))
            next img unless blob

            content_id = "omni-inline-#{message.id}-#{inline.size + 1}"
            inline << {filename: blob.filename.to_s, file_content: Base64.strict_encode64(blob.download),
              content_type: blob.content_type, content_id: content_id}
            img.sub(/src="[^"]+"/, "src=\"cid:#{content_id}\"")
          end
          [html, inline]
        end

        def blob_from_url(src)
          signed_id = src[/\/rails\/active_storage\/blobs\/[^\/]+\/([^\/]+)\//, 1]
          return if signed_id.blank?

          ActiveStorage::Blob.find_signed(signed_id)
        rescue ActiveRecord::RecordNotFound, ActiveStorage::Blob::InvalidSignedId
          nil
        end

        def header_map(payload)
          Array(payload["Headers"]).each_with_object({}) do |header, map|
            map[header["Name"].to_s.downcase] = header["Value"]
          end
        end

        def extract_address(value)
          match = value.to_s.match(/<([^>]+)>/)
          match ? match[1] : value.to_s.strip.presence
        end

        def split_from(value)
          return [nil, value] if value.blank? || !value.to_s.include?("<")

          [value.split("<").first.to_s.strip.presence, extract_address(value)]
        end

        def generate_message_id_header(message, from_address)
          domain = from_address.to_s.split("@").last
          domain.present? ? "omni-#{message.id}@#{domain}" : "omni-#{message.id}@omni.invalid"
        end

        def split_addresses(value)
          value.to_s.split(",").map { |address| extract_address(address.strip) }.reject(&:blank?)
        end
      end
    end
  end
end
