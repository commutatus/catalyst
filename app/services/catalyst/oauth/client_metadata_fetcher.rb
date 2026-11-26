require "ipaddr"
require "net/http"
require "socket"

module Catalyst
  module Oauth
    class ClientMetadataFetcher
      Error = Class.new(StandardError)
      private_constant :Error

      Result = Data.define(:metadata, :expires_in, :error) do
        def success? = error.nil?
      end

      MAX_BYTES = 5.kilobytes
      OPEN_TIMEOUT = 2
      READ_TIMEOUT = 3
      TOTAL_TIMEOUT = 5
      DEFAULT_CACHE_TTL = 1.hour
      MIN_CACHE_TTL = 5.minutes
      MAX_CACHE_TTL = 24.hours
      JSON_CONTENT_TYPE = %r{\Aapplication/(?:[\w.+-]+\+)?json\z}

      BLOCKED_NETWORKS = %w[
        0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24
        192.0.2.0/24 192.88.99.0/24 192.168.0.0/16 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24
        224.0.0.0/4 240.0.0.0/4
        ::/128 ::1/128 64:ff9b::/96 64:ff9b:1::/48 100::/64 2001::/23 2001:db8::/32 2002::/16
        fc00::/7 fe80::/10 fec0::/10 ff00::/8
      ].map { |cidr| IPAddr.new(cidr) }.freeze

      def self.call(url) = new(url).call

      def self.metadata_url?(client_id)
        client_id.is_a?(String) && client_id.start_with?("https://") &&
          URI.parse(client_id).path.to_s.delete_prefix("/").present?
      rescue URI::InvalidURIError
        false
      end

      def initialize(url)
        @url = url
      end

      def call
        uri = validated_uri
        response, body = fetch(uri, public_addresses(uri.host))
        Result.new(metadata: parse(body), expires_in: cache_ttl(response["Cache-Control"]), error: nil)
      rescue Error => e
        Result.new(metadata: nil, expires_in: nil, error: e.message)
      end

      private

      attr_reader :url

      def validated_uri
        uri = URI.parse(url)
        fail!("must be an https URL") unless uri.is_a?(URI::HTTPS) && uri.host.present?
        fail!("must not contain credentials or a fragment") if uri.userinfo || uri.fragment
        fail!("must use the default https port") unless uri.port == 443
        fail!("must not contain dot path segments") if uri.path.split("/").intersect?([".", ".."])
        uri
      rescue URI::InvalidURIError
        fail!("is not a valid URL")
      end

      def public_addresses(host)
        addresses = Addrinfo.getaddrinfo(host.delete_prefix("[").delete_suffix("]"), 443, nil, :STREAM, timeout: OPEN_TIMEOUT)
          .map { |addrinfo| IPAddr.new(addrinfo.ip_address) }.uniq
        fail!("host could not be resolved") if addresses.empty?
        unless Rails.env.development? || addresses.all? { |ip| public_ip?(ip) }
          fail!("host resolves to a private or reserved address")
        end
        addresses.map(&:to_s)
      rescue SocketError, IPAddr::InvalidAddressError, IO::TimeoutError
        fail!("host could not be resolved")
      end

      def public_ip?(ip)
        ip = ip.native if ip.ipv4_mapped? || ip.ipv4_compat?
        !ip.private? && !ip.loopback? && !ip.link_local? && BLOCKED_NETWORKS.none? { |network| network.include?(ip) }
      rescue IPAddr::InvalidAddressError
        false
      end

      def fetch(uri, addresses)
        deadline = now + TOTAL_TIMEOUT
        addresses.each_with_index do |ip, index|
          return fetch_from(uri, ip, deadline)
        rescue Net::OpenTimeout, SystemCallError
          raise if index == addresses.size - 1 || now >= deadline
        end
      rescue Error
        raise
      rescue Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout
        fail!("timed out")
      rescue OpenSSL::SSL::SSLError, SocketError, SystemCallError, IOError, Net::HTTPBadResponse, Net::ProtocolError
        fail!("could not be fetched")
      end

      def fetch_from(uri, ip, deadline)
        open_timeout = [OPEN_TIMEOUT, deadline - now].min
        Net::HTTP.start(uri.host, 443, nil, ipaddr: ip, use_ssl: true, verify_mode: OpenSSL::SSL::VERIFY_PEER,
          open_timeout:, ssl_timeout: open_timeout, read_timeout: READ_TIMEOUT,
          write_timeout: READ_TIMEOUT, max_retries: 0) do |http|
          request = Net::HTTP::Get.new(uri, "Accept" => "application/json")
          http.request(request) do |response|
            fail!("returned HTTP #{response.code}") unless response.is_a?(Net::HTTPOK)
            fail!("must be served as JSON") unless response.content_type.to_s.downcase.match?(JSON_CONTENT_TYPE)
            fail!("is larger than #{MAX_BYTES} bytes") if response.content_length.to_i > MAX_BYTES

            return [response, read_body(response, deadline)]
          end
        end
      end

      def read_body(response, deadline)
        body = +""
        response.read_body do |chunk|
          body << chunk
          fail!("is larger than #{MAX_BYTES} bytes") if body.bytesize > MAX_BYTES
          fail!("timed out") if now > deadline
        end
        body
      end

      def parse(body)
        metadata = JSON.parse(body)
        fail!("must be a JSON object") unless metadata.is_a?(Hash)
        fail!("client_id must equal the document URL") unless metadata["client_id"] == url
        fail!("must not contain a client secret") if metadata.key?("client_secret") || metadata.key?("client_secret_expires_at")
        fail!("does not support the none token endpoint auth method") unless public_client?(metadata)
        unless metadata["redirect_uris"].is_a?(Array) && metadata["redirect_uris"].all?(String)
          fail!("redirect_uris must be a list of URLs")
        end

        {client_name: metadata["client_name"].is_a?(String) ? metadata["client_name"].truncate(255) : nil,
         redirect_uris: metadata["redirect_uris"]}
      rescue JSON::ParserError
        fail!("is not valid JSON")
      end

      def public_client?(metadata)
        methods = metadata["token_endpoint_auth_methods_supported"]
        methods = metadata["token_endpoint_auth_method"] if methods.nil?
        methods = "none" if methods.nil?
        Array(methods).include?("none")
      end

      def cache_ttl(cache_control)
        directives = cache_control.to_s.downcase.split(",").map(&:strip)
        return MIN_CACHE_TTL if directives.intersect?(%w[no-store no-cache])

        max_age = directives.filter_map { |directive| directive[/\Amax-age=(\d+)\z/, 1] }.first
        return DEFAULT_CACHE_TTL unless max_age

        max_age.to_i.clamp(MIN_CACHE_TTL.to_i, MAX_CACHE_TTL.to_i).seconds
      end

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      def fail!(reason)
        raise Error, "The client metadata document #{reason}."
      end
    end
  end
end
