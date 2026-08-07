module CmAdmin
  module Mcp
    module RackApp
      @lock = Mutex.new
      @build_transport = nil

      module_function

      def call(env)
        @build_transport ||= build_transport
        @build_transport.call(env)
      end

      def build
        self
      end

      def build_transport
        @lock.synchronize do
          @build_transport ||= begin
            server = ::CmAdmin::Mcp::Server.build
            transport = ::MCP::Server::Transports::StreamableHTTPTransport.new(
              server,
              stateless: true,
              dns_rebinding_protection: false # Disabled for local development and MCP compatibility
            )
            ::CmAdmin::Mcp::Middleware::Auth.new(transport)
          end
        end
      end
    end
  end
end
