require "ipaddr"
require "net/http"
require "openssl"
require "tempfile"

module Catalyst
  module Mcp
    module Upload
      BLOCKED_NETWORKS = %w[0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12
        192.168.0.0/16 ::1/128 fc00::/7 fe80::/10].map { |cidr| IPAddr.new(cidr) }.freeze
      MAX_UPLOAD_BYTES = 500.megabytes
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

        private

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
          raise ArgumentError, "file exceeds the upload size limit" if value["base64"].to_s.bytesize > MAX_UPLOAD_BYTES / 3 * 4

          uploaded(decode_base64(value["base64"]), value["filename"], value["content_type"])
        end

        def from_url(value)
          uri = URI.parse(value["url"])
          raise ArgumentError, "url must be http or https" unless uri.is_a?(URI::HTTP)

          bytes, remote_type = download(uri, public_address(uri.host))
          filename = value["filename"].presence || File.basename(uri.path).presence || "upload"
          uploaded(bytes, filename, value["content_type"].presence || remote_type)
        rescue URI::InvalidURIError
          raise ArgumentError, "url is not valid"
        end

        def uploaded(bytes, filename, content_type)
          tempfile = Tempfile.new(["upload", File.extname(filename)], binmode: true)
          tempfile.write(bytes)
          tempfile.rewind
          ActionDispatch::Http::UploadedFile.new(tempfile:, filename:, type: content_type.presence)
        end

        def decode_base64(data)
          data.to_s.sub(/\Adata:[^,]*,/, "").unpack1("m0")
        rescue ArgumentError
          raise ArgumentError, "base64 is not valid"
        end

        def download(uri, address)
          http = Net::HTTP.new(uri.host, uri.port)
          http.ipaddr = address
          http.use_ssl = uri.scheme == "https"
          http.open_timeout = 5
          http.read_timeout = 15
          bytes = +"".b
          response = http.start do
            http.request(Net::HTTP::Get.new(uri)) do |res|
              raise ArgumentError, "url responded with #{res.code}" unless res.is_a?(Net::HTTPSuccess)

              res.read_body { |chunk| raise ArgumentError, "file exceeds the upload size limit" if (bytes << chunk).bytesize > MAX_UPLOAD_BYTES }
            end
          end
          [bytes, response.content_type]
        rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError
          raise ArgumentError, "url could not be downloaded"
        end

        def public_address(host)
          addresses = Addrinfo.getaddrinfo(host, nil).map { |info| IPAddr.new(info.ip_address.split("%").first).native }
          raise ArgumentError, "url host is not allowed" if addresses.empty? || addresses.any? { |address| blocked_address?(address) }

          addresses.first.to_s
        rescue SocketError
          raise ArgumentError, "url host is not allowed"
        end

        def blocked_address?(address)
          BLOCKED_NETWORKS.any? { |network| network.include?(address) }
        end
      end
    end
  end
end
