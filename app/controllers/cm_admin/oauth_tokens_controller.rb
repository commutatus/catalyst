module CmAdmin
  class OauthTokensController < ::ActionController::API
    wrap_parameters false

    rate_limit to: 300, within: 1.minute

    before_action :disable_caching

    def create
      result = CmAdmin::Oauth::TokenExchange.call(params, base_url: request.base_url)

      if result.success?
        render json: result.token.token_response
      else
        status = (result.error == :invalid_client) ? :unauthorized : :bad_request
        render status:, json: {error: result.error, error_description: result.error_description}
      end
    end

    # RFC 7009: unknown tokens still get a 200 so the response reveals nothing.
    def revoke
      CmOauthToken.find_by_any_token(params[:token])&.revoke!
      head :ok
    end

    private

    def disable_caching
      response.headers["Cache-Control"] = "no-store"
      response.headers["Pragma"] = "no-cache"
    end
  end
end
