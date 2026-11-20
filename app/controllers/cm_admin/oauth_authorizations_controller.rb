module CmAdmin
  class OauthAuthorizationsController < ApplicationController
    layout "cm_session"
    helper CmAdmin::ViewHelpers

    # A forged approval would hand an authorization code to whichever client the
    # attacker registered, so never rely on the host app's forgery settings here.
    protect_from_forgery with: :exception

    before_action :require_signed_in_user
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

    def build_authorization_request
      @authorization_request = CmAdmin::Oauth::AuthorizationRequest.new(params, base_url: request.base_url)
      return if @authorization_request.valid?

      if @authorization_request.redirectable_error?
        redirect_to @authorization_request.error_redirect_url, allow_other_host: true
      else
        render :error, status: :bad_request
      end
    end
  end
end
