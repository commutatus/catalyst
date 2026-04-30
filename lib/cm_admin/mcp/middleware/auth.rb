module CmAdmin
  module Mcp
    module Middleware
      class Auth
        def initialize(app)
          @app = app
        end

        def call(env)
          token = env['HTTP_AUTHORIZATION']&.sub(/\ABearer\s+/i, '')
          return unauthorized('Authorization token required') if token.blank?

          api_token = ::ApiToken.where(token_type: :pat, status: :live)
                                .where('expires_at IS NULL OR expires_at > ?', Time.current)
                                .find_by(token: token)
          return unauthorized('Invalid or expired token') unless api_token

          ::Current.user = api_token.user
          ::Current.api_token = api_token
          @app.call(env)
        end

        private

        def unauthorized(message)
          [401, { 'content-type' => 'application/json' }, [{ error: message }.to_json]]
        end
      end
    end
  end
end
