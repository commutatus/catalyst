module CmAdmin
  module Mcp
    # URLs and discovery documents for the MCP OAuth 2.1 authorization server
    # (MCP authorization spec 2025-11-25). cm-admin is both the authorization
    # server and the protected resource; its issuer is the engine mount URL.
    module Oauth
      SCOPE = "mcp".freeze

      module_function

      def enabled?
        CmAdmin.config.mcp_enabled && CmAdmin.config.mcp_oauth_enabled
      end

      def issuer(base_url)
        "#{base_url}#{CmAdmin::Engine.mount_path}"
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
          resource_name: Rails.application.config.x.project_settings.name.presence || "CmAdmin"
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
          revocation_endpoint_auth_methods_supported: ["none"]
        }
      end

      # Clients send `resource` per RFC 8707; a trailing slash is tolerated.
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
