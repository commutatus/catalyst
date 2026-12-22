module Catalyst
  class McpController < ::ActionController::API
    wrap_parameters false
    include ActiveStorage::SetCurrent

    before_action :authenticate!

    rate_limit to: 300, within: 1.minute

    def handle
      status, headers, body = transport.handle_request(request)
      response.headers.merge!(headers)
      self.status = status
      self.response_body = body
    end

    private

    def transport
      ::MCP::Server::Transports::StreamableHTTPTransport.new(
        ::Catalyst::Mcp::Server.build,
        stateless: true,
        dns_rebinding_protection: false # Disabled for local development and MCP compatibility
      )
    end

    def authenticate!
      token = extract_token
      return unauthorized("Authorization token required") if token.blank?

      if (api_token = personal_access_token(token))
        ::Current.user = api_token.user
        ::Current.api_token = api_token
      elsif (oauth_token = oauth_access_token(token))
        ::Current.user = oauth_token.user
      else
        unauthorized("Invalid or expired token", invalid_token: true)
      end
    end

    def personal_access_token(token)
      api_token = ::Catalyst::ApiToken.find_live_pat(token)
      api_token if api_token && Catalyst::Mcp::Oauth.user_can_sign_in?(api_token.user)
    end

    def oauth_access_token(token)
      return unless Catalyst::Mcp::Oauth.enabled?

      oauth_token = ::Catalyst::OauthToken.find_live_access_token(token)
      return unless oauth_token && Catalyst::Mcp::Oauth.resource_matches?(oauth_token.resource, request.base_url)

      oauth_token if Catalyst::Mcp::Oauth.user_can_sign_in?(oauth_token.user)
    end

    def extract_token
      request.authorization&.sub(/\ABearer\s+/i, "")
    end

    def unauthorized(message, invalid_token: false)
      if Catalyst::Mcp::Oauth.enabled?
        challenge = %(Bearer resource_metadata="#{Catalyst::Mcp::Oauth.protected_resource_metadata_url(request.base_url)}")
        challenge += %(, scope="#{Catalyst::Mcp::Oauth::SCOPE}")
        challenge += %(, error="invalid_token") if invalid_token
        response.headers["WWW-Authenticate"] = challenge
      end
      render json: {error: message}, status: :unauthorized
    end
  end
end
