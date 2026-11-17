# frozen_string_literal: true

module Users
  class PasswordsController < Devise::PasswordsController
    layout "cm_session"
    helper CmAdmin::ViewHelpers

    rate_limit to: 60, within: 1.minute

    before_action :validate_reset_password_token
    skip_before_action :assert_reset_token_passed, :require_no_authentication

    def edit
      @email = @resource.email
    end

    def update
      if params[:password].blank? || params[:password_confirmation].blank?
        flash[:alert] = "Password and Confirm Password are required"
        return redirect_to edit_user_password_path(reset_password_token: params[:reset_password_token])
      end

      if @resource.update(password: params[:password],
        password_confirmation: params[:password_confirmation],
        reset_password_token: nil)
        flash[:notice] = "Password updated successfully. Log in to access your account."
        redirect_to "/users/sign_in"
      else
        flash[:alert] = @resource.errors.full_messages.join("<br>")
        redirect_to edit_user_password_path(reset_password_token: params[:reset_password_token])
      end
    end

    private

    def validate_reset_password_token
      sign_out(current_user) if current_user.present?

      @resource = resource_class.find_by(reset_password_token: params[:reset_password_token])
      if params[:reset_password_token].blank? || @resource.blank?
        flash[:alert] = "Invalid Password Token"
        return redirect_to "/users/sign_in"
      end

      return if @resource.reset_password_sent_at.present? && @resource.reset_password_sent_at > 30.minutes.ago

      flash[:alert] = "Token expired"
      redirect_to "/users/sign_in"
    end
  end
end
