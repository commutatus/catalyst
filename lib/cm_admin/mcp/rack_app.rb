module CmAdmin
  module Mcp
    # Lazily builds the MCP server and Streamable HTTP transport on first
    # request so the engine can mount it without forcing eager-load at boot.
    module RackApp
      class App
        def initialize
          @lock = Mutex.new
        end

        def call(env)
          ensure_built!
          @transport.call(env)
        end

        private

        def ensure_built!
          return if @transport

          @lock.synchronize do
            return if @transport

            server = ::CmAdmin::Mcp::Server.build
            transport = ::MCP::Server::Transports::StreamableHTTPTransport.new(server, stateless: true)
            @transport = ::CmAdmin::Mcp::Middleware::Auth.new(transport)
          end
        end
      end

      module_function

      def build
        App.new
      end
    end
  end
end
