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
        flash[:alert] = 'User not found.'
      end
      redirect_back(fallback_location: sign_in_with_credentials_path(email: params[:email]))
    end

    def reset_password_otp
      @email = params[:email]
    end

    def send_reset_password_otp
      user = User.find_by(email: params[:email])
      if user.present?
        otp_request = user.create_otp_request
        if otp_request.errors.any?
          flash[:alert] = otp_request.errors.full_messages.join(', ')
        else
          flash[:success] = 'OTP has been resent to your email.'
        end
      else
        flash[:alert] = 'User not found.'
      end
      redirect_to reset_password_otp_path(email: params[:email])
    end

    def validate_reset_password_otp
      user = User.find_by(email: params[:email])
      otp = params[:otp]
      if user.present? && user.verify_otp(otp)
        user.update_columns(reset_password_token: Devise.friendly_token(20), reset_password_sent_at: Time.current)
        redirect_to edit_user_password_path(reset_password_token: user.reset_password_token)
      else
        flash[:alert] = 'Invalid OTP'
        redirect_back(fallback_location: reset_password_otp_path(email: params[:email]))
      end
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
  end
end
