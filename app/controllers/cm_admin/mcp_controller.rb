module CmAdmin
  class McpController < ::ActionController::API
    wrap_parameters false

    before_action :authenticate!

    TRANSPORT_MUTEX = Mutex.new
    private_constant :TRANSPORT_MUTEX

    class << self
      def transport
        @transport ||= TRANSPORT_MUTEX.synchronize do
          @transport ||= ::MCP::Server::Transports::StreamableHTTPTransport.new(
            ::CmAdmin::Mcp::Server.build,
            stateless: true,
            dns_rebinding_protection: false # Disabled for local development and MCP compatibility
          )
        end
      end
    end

    def handle
      status, headers, body = self.class.transport.handle_request(request)
      response.headers.merge!(headers)
      self.status = status
      self.response_body = body
    end

    private

    def authenticate!
      token = extract_token
      return unauthorized("Authorization token required") if token.blank?

      result = CmAdmin::Mcp::TokenAuthenticator.call(token:)
      return unauthorized(result[:errors].first) unless result[:success]

      ::Current.user = result[:api_token].user
      ::Current.api_token = result[:api_token]
    end

    def extract_token
      header_token = request.authorization&.sub(/\ABearer\s+/i, "")
      return header_token if header_token.present?

      params.dig("auth", "token")
    end

    def unauthorized(message)
      render json: {error: message}, status: :unauthorized
    end
  end
end
