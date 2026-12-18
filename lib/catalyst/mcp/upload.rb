require "net/http"
require "openssl"
require "tempfile"
require "timeout"

module Catalyst
  module Mcp
    module Upload
      MAX_UPLOAD_BYTES = 500.megabytes
      ALLOWED_URL_PORTS = [80, 443].freeze
      DATA_URL_PREFIX = /\Adata:[^,]*,/
      DOWNLOAD_TIMEOUT = 60
      SIGNED_ID_PURPOSE = :mcp_file_upload

      class << self
        def attachable(value)
          raise ArgumentError, "file must be an object with signed_id, base64 or url" unless value.is_a?(Hash)

          if value["signed_id"].present?
            blob_for(value["signed_id"])
          elsif value["url"].present?
            from_url(value)
          elsif value["base64"].present?
            from_base64(value)
          else
            raise ArgumentError, "file needs signed_id, base64 or url"
          end
        end

        def request_upload(filename:, byte_size:, checksum:, content_type: nil)
          raise ArgumentError, "filename is required" if filename.blank?
          raise ArgumentError, "checksum must be the base64 MD5 of the file" unless checksum.to_s.match?(/\A[A-Za-z0-9+\/]{22}==\z/)

          size = byte_size.to_i
          raise ArgumentError, "byte_size must be positive" unless size.positive?
          raise ArgumentError, "file exceeds the upload size limit" if size > MAX_UPLOAD_BYTES

          blob = ActiveStorage::Blob.create_before_direct_upload!(
            filename: filename.to_s, byte_size: size, checksum:,
            content_type: content_type.presence || Rack::Mime.mime_type(File.extname(filename.to_s), "application/octet-stream"),
            metadata: {"requested_by_id" => ::Current.user&.id}
          )
          {
            upload_url: blob.service_url_for_direct_upload(expires_in: 15.minutes),
            upload_headers: blob.service_headers_for_direct_upload,
            signed_id: blob.signed_id(purpose: SIGNED_ID_PURPOSE, expires_in: 1.hour)
          }
        end

        def inline_limit_label = ActiveSupport::NumberHelper.number_to_human_size(max_inline_bytes)

        private

        def max_inline_bytes = ::Catalyst.config.mcp_max_inline_upload_size

        def inline_limit_exceeded!
          raise ArgumentError, "file exceeds the #{inline_limit_label} limit for url and base64 uploads, use file_upload_request instead"
        end

        def blob_for(signed_id)
          blob = ActiveStorage::Blob.find_signed(signed_id.to_s, purpose: SIGNED_ID_PURPOSE)
          raise ArgumentError, "signed_id is not valid or has expired" unless blob
          raise ArgumentError, "signed_id was issued to another user" unless blob.metadata["requested_by_id"] == ::Current.user&.id
          raise ArgumentError, "signed_id was already used" if blob.metadata["consumed"] || blob.attachments.exists?
          raise ArgumentError, "file upload not completed" unless blob.service.exist?(blob.key)

          blob
        end

        def from_base64(value)
          raise ArgumentError, "filename is required with base64" if value["filename"].blank?

          bytes = decode_base64(value["base64"].to_s)
          tempfile = build_tempfile(value["filename"])
          tempfile.write(bytes)
          uploaded(tempfile, value["filename"], value["content_type"])
        end

        def from_url(value)
          uri = URI.parse(value["url"])
          raise ArgumentError, "url must be http or https" unless uri.is_a?(URI::HTTP) && uri.host.present?
          raise ArgumentError, "url must use port 80 or 443" unless ALLOWED_URL_PORTS.include?(uri.port)

          filename = value["filename"].presence || File.basename(uri.path).presence || "upload"
          tempfile = build_tempfile(filename)
          remote_type = download(uri, public_address(uri), tempfile)
          uploaded(tempfile, filename, value["content_type"].presence || remote_type)
        rescue URI::InvalidURIError
          raise ArgumentError, "url is not valid"
        rescue
          tempfile&.close!
          raise
        end

        def build_tempfile(filename) = Tempfile.new(["upload", File.extname(filename)], binmode: true)

        def uploaded(tempfile, filename, content_type)
          tempfile.rewind
          ActionDispatch::Http::UploadedFile.new(tempfile:, filename:, type: content_type.presence)
        end

        def decode_base64(data)
          encoded = data.delete_prefix(data[DATA_URL_PREFIX].to_s)
          inline_limit_exceeded! if encoded.bytesize > max_inline_bytes.ceildiv(3) * 4

          begin
            bytes = encoded.unpack1("m0")
          rescue ArgumentError
            raise ArgumentError, "base64 is not valid"
          end
          inline_limit_exceeded! if bytes.bytesize > max_inline_bytes
          bytes
        end

        def download(uri, address, tempfile)
          http = Net::HTTP.new(uri.host, uri.port)
          http.ipaddr = address
          http.use_ssl = uri.scheme == "https"
          http.open_timeout = 5
          http.read_timeout = 15
          http.ignore_eof = false
          http.max_retries = 0 # a retry would append to the bytes already written
          response = Timeout.timeout(DOWNLOAD_TIMEOUT) do
            http.start { http.request(Net::HTTP::Get.new(uri)) { |res| write_body(res, tempfile) } }
          end
          response.content_type
        rescue Timeout::Error, EOFError, SocketError, SystemCallError, OpenSSL::SSL::SSLError
          raise ArgumentError, "url could not be downloaded"
        end

        def write_body(response, tempfile)
          raise ArgumentError, "url responded with #{response.code}" unless response.is_a?(Net::HTTPSuccess)

          inline_limit_exceeded! if response.content_length.to_i > max_inline_bytes

          written = 0
          response.read_body do |chunk|
            written += chunk.bytesize
            inline_limit_exceeded! if written > max_inline_bytes
            tempfile.write(chunk)
          end
        end

        def public_address(uri)
          addresses = ::Catalyst::PublicAddress.resolve(uri.host, uri.port)
          unless addresses.any? && addresses.all? { |address| ::Catalyst::PublicAddress.public?(address) }
            raise ArgumentError, "url host is not allowed"
          end

          addresses.first.to_s
        rescue SocketError
          raise ArgumentError, "url host is not allowed"
        end
      end
    end
  end
end
