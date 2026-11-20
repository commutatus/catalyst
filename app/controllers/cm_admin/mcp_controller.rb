module CmAdmin
  class McpController < ::ActionController::API
    wrap_parameters false
    include ActiveStorage::SetCurrent

    before_action :authenticate!

    rate_limit to: 300, within: 1.minute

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

      if (api_token = ::ApiToken.find_live_pat(token))
        ::Current.user = api_token.user
        ::Current.api_token = api_token
      elsif (oauth_token = oauth_access_token(token))
        ::Current.user = oauth_token.user
      else
        unauthorized("Invalid or expired token", invalid_token: true)
      end
    end

    def oauth_access_token(token)
      return unless CmAdmin::Mcp::Oauth.enabled?

      oauth_token = ::CmOauthToken.find_live_access_token(token)
      oauth_token if oauth_token && CmAdmin::Mcp::Oauth.resource_matches?(oauth_token.resource, request.base_url)
    end

    def extract_token
      header_token = request.authorization&.sub(/\ABearer\s+/i, "")
      return header_token if header_token.present?

      params.dig("auth", "token")
    end

    # The WWW-Authenticate header is how OAuth clients such as Claude find the
    # authorization server (MCP authorization spec, RFC 9728 section 5.1).
    def unauthorized(message, invalid_token: false)
      if CmAdmin::Mcp::Oauth.enabled?
        challenge = %(Bearer resource_metadata="#{CmAdmin::Mcp::Oauth.protected_resource_metadata_url(request.base_url)}")
        challenge += %(, scope="#{CmAdmin::Mcp::Oauth::SCOPE}")
        challenge += %(, error="invalid_token") if invalid_token
        response.headers["WWW-Authenticate"] = challenge
      end
      render json: {error: message}, status: :unauthorized
    end
  end
end
