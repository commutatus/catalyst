module Catalyst
  module Mcp
    module Tools
      module Global
        class FileUploadRequestTool < Base
          tool_name "file_upload_request"
          description "Start a file upload without sending the file through the chat. Returns upload_url, upload_headers and signed_id. " \
            "PUT the file bytes to upload_url with upload_headers (for example with curl --upload-file), then pass " \
            "{\"signed_id\": ...} as the value of a file field in a create or update tool, or embed it in a rich text " \
            "(HTML) field as <action-text-attachment signed-id=\"...\"></action-text-attachment>. The URL expires in 15 minutes " \
            "and the signed_id in 1 hour."
          input_schema({
            type: "object",
            properties: {
              filename: {type: "string", description: "File name including extension, such as logo.png"},
              content_type: {type: "string", description: "MIME type such as image/png. Detected from the file name when omitted"},
              byte_size: {type: "integer", description: "File size in bytes. Maximum 500 MB"},
              checksum: {type: "string", description: "Base64-encoded MD5 of the file, e.g. `openssl dgst -md5 -binary FILE | base64`. Storage verifies the upload against it"}
            },
            required: %w[filename byte_size checksum]
          })
          annotations WRITE_ONLY_ANNOTATIONS

          class << self
            def visible_to?(granted)
              super && granted.any? { |(_model_name, action_name)| %w[create update].include?(action_name) }
            end

            def perform(args, _server_context)
              raise ::Pundit::NotAuthorizedError unless create_or_update_permitted?

              ::Catalyst::Mcp::Upload.request_upload(**args.slice("filename", "content_type", "byte_size", "checksum").symbolize_keys)
            end

            private

            def create_or_update_permitted?
              Array(::Catalyst::Current.user_permissions).any? { |permission| %w[create update].include?(permission.action_name.to_s) }
            end
          end
        end
      end
    end
  end
end
