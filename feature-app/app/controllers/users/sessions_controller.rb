# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    layout 'cm_session'
    helper CmAdmin::ViewHelpers

    before_action :authenticate_user!, only: :update_password

    def validate_email
      warden.authenticate!(:cm_admin_authenticatable)
    end

    def new
      self.resource = resource_class.new(sign_in_params)
      clean_up_passwords(resource)
      respond_with(resource, serialize_options(resource))
    end

    def sign_in_with_credentials
      @email = params[:email]
    end

    def validate_credentials
      CmAdmin.config.auth_method == :password ? validate_password : validate_otp
    end

    def resend_otp
      user = User.find_by(email: params[:email])
      if user.present?
        otp_request = user.create_otp_request
        if otp_request.errors.any?
          flash[:alert] = otp_request.errors.full_messages.join(', ')
        else
          flash[:success] = 'OTP has been resent to your email.'
        end
      else
        flash[:alert] = 'We couldn’t find an account with that email. Please check and try again.'
      end
      redirect_back(fallback_location: sign_in_with_credentials_path(email: params[:email]))
    end

    def send_reset_password_email
      user = User.find_by(email: params[:email])
      if user.present?
        user.update_columns(reset_password_token: Devise.friendly_token(20), reset_password_sent_at: Time.current)
        reset_password_email(user)
        flash[:success] = 'We’ve sent you a password reset link. Check your email to continue.'
      else
        flash[:alert] = 'We couldn’t find an account with that email. Please check and try again.'
      end
      redirect_to sign_in_with_credentials_path(email: params[:email])
    end

    def update_password
      if current_user.update(password: params[:password], password_confirmation: params[:password_confirmation])
        bypass_sign_in(current_user)
        render json: { success: true, message: 'Password updated successfully' }
      else
        errors = current_user.errors.full_messages.join('<br>')
        render json: { success: false, message: errors }, status: :unprocessable_entity
      end
    end

    private

    def validate_otp
      user = User.find_by(email: params[:email])
      otp = params[:otp]
      if user.present? && user.verify_otp(otp)
        sign_in(user)
        flash[:success] = 'Success'
        redirect_to session[:user_return_to].presence || current_user&.cm_role&.default_redirect_path || '/cm_admin/users'
      else
        flash[:alert] = 'Invalid OTP'
        redirect_back(fallback_location: sign_in_with_credentials_path(email: params[:email]))
      end
    end

    def validate_password
      user = User.find_by(email: params[:email])
      password = params[:password]
      if user.present? && user.valid_password?(password)
        sign_in(user)
        flash[:success] = 'Success'
        redirect_to current_user&.cm_role&.default_redirect_path || '/cm_admin/users'
      else
        flash[:alert] = 'Invalid password'
        redirect_back(fallback_location: sign_in_with_credentials_path(email: params[:email]))
      end
    end

    def reset_password_email(user)
      body = <<~HTML
        <p>Hi #{user.full_name},</p>
        <p>We received a request to reset your password for your <strong>#{Rails.application.config.x.project_settings.name}</strong> account.</p>
        <p>Click the button below to set a new password:</p>
        <p><a href="#{edit_user_password_url(reset_password_token: user.reset_password_token)}">Reset Password</a></p>
        <p>This link will expire in <strong>30 minutes</strong> for your security.</p>
        <p>If you didn’t request this change, you can safely ignore this email — your password will remain the same.</p>
      HTML
      CmAdmin.send_email(
        to: user.email,
        subject: 'Reset your password',
        body: body
      )
    end
  end
end
