module Catalyst
  class OauthAuthorizationsController < ApplicationController
    include Catalyst::RequiresAuthentication

    layout "ct_session"
    helper Catalyst::ViewHelpers

    protect_from_forgery with: :exception

    before_action :require_signed_in_user
    before_action :require_mcp_access
    before_action :build_authorization_request

    def new
    end

    def create
      if params[:decision] == "approve"
        grant = @authorization_request.issue_grant!(current_user)
        redirect_to @authorization_request.success_redirect_url(grant.code), allow_other_host: true
      else
        redirect_to @authorization_request.error_redirect_url(:access_denied, "The user denied access."),
          allow_other_host: true
      end
    end

    private

    def require_signed_in_user
      return if current_user.present?

      respond_to?(:authenticate_user!, true) ? authenticate_user! : head(:unauthorized)
    end

    def require_mcp_access
      return if Catalyst::Mcp::Oauth.user_can_sign_in?(current_user)

      render :no_access, status: :forbidden
    end

    def build_authorization_request
      @authorization_request = Catalyst::Oauth::AuthorizationRequest.new(params, base_url: request.base_url)
      return if @authorization_request.valid?

      if @authorization_request.redirectable_error?
        redirect_to @authorization_request.error_redirect_url, allow_other_host: true
      else
        render :error, status: :bad_request
      end
    end
  end
end
