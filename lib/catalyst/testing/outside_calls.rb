require "ipaddr"
require "socket"

module Catalyst
  module Testing
    # Refuses connections to other machines while a block runs, so pressing every action never reaches a real service.
    module OutsideCalls
      class Blocked < StandardError; end

      # WebMock and VCR refuse a request before it opens a connection.
      BLOCKED_BY_APP = %w[WebMock::NetConnectNotAllowedError VCR::Errors::UnhandledHTTPRequestError].freeze

      module Guard
        def initialize(host, ...)
          OutsideCalls.check!(host)
          super
        end
      end

      module TcpGuard
        def tcp(host, ...)
          OutsideCalls.check!(host)
          super
        end
      end

      class << self
        # Returns the hosts the block tried to reach.
        def block
          install
          @hosts = []
          yield
          @hosts.uniq
        rescue Exception => error # rubocop:disable Lint/RescueException
          raise unless BLOCKED_BY_APP.include?(error.class.name)

          [*@hosts, error.message[%r{https?://[^/\s:]+}] || "another service"].uniq
        ensure
          @hosts = nil
        end

        def check!(host)
          return if @hosts.nil? || local?(host)

          @hosts << host.to_s
          raise Blocked, "Catalyst blocked a connection to #{host} during a test"
        end

        private

        def install
          TCPSocket.prepend(Guard) unless TCPSocket < Guard
          Socket.singleton_class.prepend(TcpGuard) unless Socket.singleton_class < TcpGuard
        end

        # A name without a dot is a machine on the same network, such as a database container.
        def local?(host)
          return true if host.blank? || host.to_s.exclude?(".") && host.to_s.exclude?(":")

          address = IPAddr.new(host.to_s)
          address.loopback? || address.private?
        rescue IPAddr::Error
          false
        end
      end
    end
  end
end
