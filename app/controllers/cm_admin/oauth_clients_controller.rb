module CmAdmin
  # Dynamic Client Registration (RFC 7591). Every client is registered as a
  # public client that authenticates with PKCE instead of a secret.
  class OauthClientsController < ::ActionController::API
    wrap_parameters false

    rate_limit to: 60, within: 1.minute

    def create
      client = CmOauthClient.new(client_name: params[:client_name].presence&.to_s, redirect_uris:)

      if client.save
        render status: :created, json: {
          client_id: client.client_id,
          client_id_issued_at: client.created_at.to_i,
          client_name: client.client_name,
          redirect_uris: client.redirect_uris,
          grant_types: %w[authorization_code refresh_token],
          response_types: ["code"],
          token_endpoint_auth_method: "none"
        }.compact
      else
        render status: :bad_request, json: {
          error: "invalid_redirect_uri",
          error_description: client.errors.full_messages.to_sentence
        }
      end
    end

    private

    def redirect_uris
      value = params[:redirect_uris]
      if value.is_a?(Array)
        value.map { |uri| uri.is_a?(String) ? uri : uri.to_s }
      else
        []
      end
    end
  end
end
