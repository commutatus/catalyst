module CmAdmin
  class OauthMetadataController < ::ActionController::API
    include CmAdmin::McpOauthAvailability

    before_action :ensure_engine_path, only: %i[root_protected_resource root_authorization_server]

    def protected_resource
      render json: CmAdmin::Mcp::Oauth.protected_resource_metadata(request.base_url)
    end

    def authorization_server
      render json: CmAdmin::Mcp::Oauth.authorization_server_metadata(request.base_url)
    end

    def root_protected_resource = protected_resource

    def root_authorization_server = authorization_server

    private

    def ensure_engine_path
      expected = (action_name == "root_protected_resource") ? "#{CmAdmin::Engine.mount_path}/mcp" : CmAdmin::Engine.mount_path
      head :not_found unless "/#{params[:path]}" == expected
    end
  end
end
