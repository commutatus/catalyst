module CmAdmin
  class OauthMetadataController < ::ActionController::API
    before_action :ensure_engine_path, only: %i[root_protected_resource root_authorization_server]

    def protected_resource
      render json: CmAdmin::Mcp::Oauth.protected_resource_metadata(request.base_url)
    end

    def authorization_server
      render json: CmAdmin::Mcp::Oauth.authorization_server_metadata(request.base_url)
    end

    # RFC 8414 and RFC 9728 put the issuer's or resource's path after the
    # well-known segment at the host root, e.g.
    # /.well-known/oauth-authorization-server/cm_admin, so these are drawn on
    # the host app's routes and only answer for cm-admin's own paths.
    def root_protected_resource = protected_resource

    def root_authorization_server = authorization_server

    private

    def ensure_engine_path
      expected = (action_name == "root_protected_resource") ? "#{CmAdmin::Engine.mount_path}/mcp" : CmAdmin::Engine.mount_path
      head :not_found unless "/#{params[:path]}" == expected
    end
  end
end
