module Catalyst
  module Oauth
    class AuthorizationRequest
      PARAMS = %i[client_id redirect_uri response_type state code_challenge code_challenge_method resource scope].freeze

      attr_reader :client, :error, :error_description, :params

      def initialize(params, base_url:)
        @params = params.slice(*PARAMS).permit(*PARAMS).to_h.symbolize_keys.transform_values(&:to_s)
        @base_url = base_url
        validate
      end

      def valid? = error.nil?

      def redirectable_error?
        error.present? && client.present? && redirect_uri_allowed?
      end

      def redirect_uri = params[:redirect_uri]

      def resource = params[:resource].presence || Catalyst::Mcp::Oauth.resource_url(base_url)

      def redirect_host = URI.parse(redirect_uri).host

      def loopback_redirect?
        uri = Catalyst::OauthClient.parse_uri(redirect_uri)
        uri.present? && Catalyst::OauthClient.loopback?(uri)
      end

      def issue_grant!(user)
        Catalyst::OauthGrant.issue!(
          ct_oauth_client: client, user:, redirect_uri:, code_challenge: params[:code_challenge],
          resource:, scope: Catalyst::Mcp::Oauth::SCOPE
        )
      end

      def success_redirect_url(code) = callback_url(code:, state: params[:state].presence)

      def error_redirect_url(error = self.error, description = error_description)
        callback_url(error:, error_description: description, state: params[:state].presence)
      end

      private

      attr_reader :base_url

      def validate
        @client, metadata_error = find_client
        return fail!(:invalid_client, metadata_error || "Unknown client_id.") unless client
        return fail!(:invalid_redirect_uri, "redirect_uri is not registered for this client.") unless redirect_uri_allowed?
        return fail!(:unsupported_response_type, "response_type must be code.") unless params[:response_type] == "code"
        return fail!(:invalid_request, "code_challenge is required (PKCE).") unless params[:code_challenge].to_s.match?(/\A[A-Za-z0-9\-_]{43}\z/)
        return fail!(:invalid_request, "code_challenge_method must be S256.") unless params[:code_challenge_method] == "S256"

        if params[:resource].present? && !Catalyst::Mcp::Oauth.resource_matches?(params[:resource], base_url)
          fail!(:invalid_target, "resource must be #{Catalyst::Mcp::Oauth.resource_url(base_url)}.")
        end
      end

      def find_client
        client_id = params[:client_id]
        return [nil, nil] if client_id.blank?

        if Catalyst::Mcp::Oauth.client_metadata_documents_enabled? && Catalyst::Oauth::ClientMetadataFetcher.metadata_url?(client_id)
          Catalyst::OauthClient.find_or_refresh_from_metadata(client_id)
        else
          [Catalyst::OauthClient.find_by(client_id:), nil]
        end
      end

      def redirect_uri_allowed?
        @redirect_uri_allowed ||= client.redirect_uri_allowed?(redirect_uri)
      end

      def fail!(error, description)
        @error = error
        @error_description = description
        nil
      end

      def callback_url(**query)
        uri = URI.parse(redirect_uri)
        uri.query = [uri.query.presence, query.compact.to_query.presence].compact.join("&")
        uri.to_s
      end
    end
  end
end
