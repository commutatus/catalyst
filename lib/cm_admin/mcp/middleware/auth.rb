module CmAdmin
  module Mcp
    module Middleware
      # Validates a Bearer Personal Access Token (PAT) against the host app's
      # ApiToken model and populates Current/CmCurrent so downstream tools and
      # Pundit policies see the authenticated user exactly like a regular
      # cm-admin web request would.
      class Auth
        def initialize(app)
          @app = app
        end

        def call(env)
          token = extract_token(env)
          return unauthorized('Authorization token required') if token.blank?

          api_token = lookup_token(token)
          return unauthorized('Invalid or expired token') unless api_token

          assign_current!(api_token)
          @app.call(env)
        ensure
          ::Current.reset if defined?(::Current)
          ::CmCurrent.reset if defined?(::CmCurrent)
        end

        private

        def extract_token(env)
          header = env['HTTP_AUTHORIZATION']
          return nil if header.blank?

          header.sub(/\ABearer\s+/i, '').presence
        end

        def lookup_token(token)
          return nil unless defined?(::ApiToken)

          ::ApiToken
            .where(token_type: :pat, status: :live)
            .where('expires_at IS NULL OR expires_at > ?', Time.current)
            .find_by(token: token)
        end

        def assign_current!(api_token)
          user = api_token.user
          ::Current.user = user
          ::Current.api_token = api_token if ::Current.respond_to?(:api_token=)
          return unless defined?(::CmCurrent) && user.respond_to?(:cm_role) && user.cm_role.present?

          ::CmCurrent.user_permissions = ::Rails.cache.fetch(
            "cm_permissions:#{user.cm_role.cache_key_with_version}",
            expires_in: 1.day
          ) { user.cm_role.cm_permissions }
        end

        def unauthorized(message)
          [401, { 'content-type' => 'application/json' }, [{ error: message }.to_json]]
        end
      end
    end
  end
end
