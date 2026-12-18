# frozen_string_literal: true

module Users
  class PasswordsController < Devise::PasswordsController
    layout "ct_session"
    helper Catalyst::ViewHelpers

    include Catalyst::SendsContentSecurityPolicy

    rate_limit to: 60, within: 1.minute

    before_action :validate_reset_password_token
    skip_before_action :assert_reset_token_passed, :require_no_authentication

    def edit
      @email = @resource.email
    end

    def update
      result = Catalyst::Auth::ResetPassword.call(
        user: @resource,
        password: params[:password],
        password_confirmation: params[:password_confirmation]
      )

      if result[:success]
        flash[:notice] = "Password updated successfully. Log in to access your account."
        redirect_to "/users/sign_in"
      else
        flash[:alert] = helpers.safe_join(result[:errors], helpers.tag.br)
        redirect_to edit_user_password_path(reset_password_token: params[:reset_password_token])
      end
    end

    private

    def validate_reset_password_token
      sign_out(current_user) if current_user.present?

      result = Catalyst::Auth::ValidatePasswordResetToken.call(token: params[:reset_password_token], resource_class:)
      if result[:success]
        @resource = result[:user]
      else
        flash[:alert] = (result[:reason] == :expired) ? "Token expired" : "Invalid Password Token"
        redirect_to "/users/sign_in"
      end
    end
  end
end
