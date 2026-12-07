module Catalyst
  module Mcp
    module Oauth
      SCOPE = "mcp".freeze

      module_function

      def enabled?
        Catalyst.config.mcp_enabled && Catalyst.config.mcp_oauth_enabled
      end

      def available?
        return false unless enabled?
        return true if tables_present?

        unless @missing_tables_logged
          @missing_tables_logged = true
          Rails.logger.warn("[catalyst] MCP OAuth is off until its tables exist: run `rails generate catalyst:add_mcp_oauth` and `rails db:migrate`, or set `config.mcp_oauth_enabled = false`.")
        end
        false
      end

      def tables_present?
        [Catalyst::OauthClient, Catalyst::OauthGrant, Catalyst::OauthToken].all?(&:table_exists?)
      rescue ActiveRecord::ActiveRecordError
        false
      end

      def client_metadata_documents_enabled?
        Catalyst.config.mcp_oauth_client_metadata_documents
      end

      def issuer(base_url)
        "#{base_url}#{Catalyst::Engine.mount_path}"
      end

      def resource_url(base_url)
        "#{issuer(base_url)}/mcp"
      end

      def protected_resource_metadata_url(base_url)
        "#{issuer(base_url)}/.well-known/oauth-protected-resource"
      end

      def protected_resource_metadata(base_url)
        {
          resource: resource_url(base_url),
          authorization_servers: [issuer(base_url)],
          scopes_supported: [SCOPE],
          bearer_methods_supported: ["header"],
          resource_name: Rails.application.config.x.project_settings.name.presence || "Catalyst"
        }
      end

      def authorization_server_metadata(base_url)
        issuer = issuer(base_url)
        {
          issuer:,
          authorization_endpoint: "#{issuer}/oauth/authorize",
          token_endpoint: "#{issuer}/oauth/token",
          registration_endpoint: "#{issuer}/oauth/register",
          revocation_endpoint: "#{issuer}/oauth/revoke",
          scopes_supported: [SCOPE],
          response_types_supported: ["code"],
          grant_types_supported: %w[authorization_code refresh_token],
          code_challenge_methods_supported: ["S256"],
          token_endpoint_auth_methods_supported: ["none"],
          revocation_endpoint_auth_methods_supported: ["none"],
          client_id_metadata_document_supported: client_metadata_documents_enabled? || nil
        }.compact
      end

      def user_can_sign_in?(user)
        !user.respond_to?(:active_for_authentication?) || user.active_for_authentication?
      end

      def resource_matches?(resource, base_url)
        resource.to_s.chomp("/") == resource_url(base_url)
      end

      def generate_secret(prefix)
        "#{prefix}_#{SecureRandom.urlsafe_base64(32)}"
      end

      def digest(secret)
        Digest::SHA256.hexdigest(secret.to_s)
      end
    end
  end
end
