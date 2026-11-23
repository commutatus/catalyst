module CmAdmin
  module McpOauthAvailability
    extend ActiveSupport::Concern

    included do
      prepend_before_action :ensure_mcp_oauth_available
    end

    private

    def ensure_mcp_oauth_available
      head :not_found unless CmAdmin::Mcp::Oauth.available?
    end
  end
end
