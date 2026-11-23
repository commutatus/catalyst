module Catalyst
  module Oauth
    class TokenExchange
      Result = Data.define(:token, :error, :error_description) do
        def success? = error.nil?
      end

      def self.call(...) = new(...).call

      def initialize(params, base_url:)
        @params = params
        @base_url = base_url
      end

      def call
        case params[:grant_type]
        when "authorization_code" then exchange_code
        when "refresh_token" then refresh
        when nil, "" then failure(:invalid_request, "grant_type is required.")
        else failure(:unsupported_grant_type, "Only authorization_code and refresh_token are supported.")
        end
      end

      private

      attr_reader :params, :base_url

      def exchange_code
        grant = Catalyst::OauthGrant.find_by_code(params[:code])
        return invalid_grant("Unknown authorization code.") unless grant
        return failure(:invalid_client, "client_id does not match the authorization code.") unless grant.cm_oauth_client.client_id == params[:client_id]
        return invalid_grant("redirect_uri does not match the authorization request.") unless grant.redirect_uri == params[:redirect_uri]
        return invalid_grant("Authorization code has expired.") if grant.expired?
        return invalid_grant("code_verifier does not match the code_challenge.") unless grant.pkce_verified?(params[:code_verifier])
        return invalid_target unless resource_allowed?(grant.resource)
        return revoke_for_inactive_user(grant) unless Catalyst::Mcp::Oauth.user_can_sign_in?(grant.user)

        unless grant.redeem!
          grant.revoke_tokens!
          return invalid_grant("Authorization code has already been used.")
        end

        success(Catalyst::OauthToken.issue!(grant))
      end

      def refresh
        token = Catalyst::OauthToken.find_by_refresh_token(params[:refresh_token])
        return invalid_grant("Unknown refresh token.") unless token
        return failure(:invalid_client, "client_id does not match the refresh token.") unless token.cm_oauth_client.client_id == params[:client_id]
        return invalid_target unless resource_allowed?(token.resource)
        return invalid_grant("Refresh token has expired.") if token.refresh_expired?
        return revoke_for_inactive_user(token.cm_oauth_grant) unless Catalyst::Mcp::Oauth.user_can_sign_in?(token.user)

        unless token.revoke!
          token.cm_oauth_grant.revoke_tokens!
          return invalid_grant("Refresh token has been revoked.")
        end

        success(Catalyst::OauthToken.issue!(token.cm_oauth_grant))
      end

      def revoke_for_inactive_user(grant)
        grant.redeem!
        grant.revoke_tokens!
        invalid_grant("The user can no longer sign in.")
      end

      def resource_allowed?(granted_resource)
        params[:resource].blank? || params[:resource].to_s.chomp("/") == granted_resource.chomp("/")
      end

      def success(token) = Result.new(token:, error: nil, error_description: nil)

      def invalid_grant(description) = failure(:invalid_grant, description)

      def invalid_target = failure(:invalid_target, "resource does not match the authorization.")

      def failure(error, description) = Result.new(token: nil, error:, error_description: description)
    end
  end
end
