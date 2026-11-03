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

      api_token = ::ApiToken.where(token_type: :pat)
        .where("expires_at IS NULL OR expires_at > ?", Time.current)
        .find_by(token: token)
      return unauthorized("Invalid or expired token") unless api_token

      ::Current.user = api_token.user
      ::Current.api_token = api_token
      set_current_user_permission
    end

    def extract_token
      header_token = request.authorization&.sub(/\ABearer\s+/i, "")
      return header_token if header_token.present?

      params.dig("auth", "token")
    end

    def set_current_user_permission
      cm_role = ::Current.user.cm_role if ::Current.user.respond_to?(:cm_role)
      return unless cm_role.present?

      cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: 1.day) do
        cm_role.cm_permissions
      end
      ::CmCurrent.user_permissions = cm_permissions || []
    end

    def unauthorized(message)
      render json: {error: message}, status: :unauthorized
    end
  end
end
