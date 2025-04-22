# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    before_action :password_authenticable?, only: %i[new create validate_credentials]
    def validate_email
        user  = warden.authenticate!(auth_options)
        user
    rescue ActiveRecord::RecordNotFound
      flash[:alert] = "This email doesn’t match our records. Please contact your admin for help."
      redirect_back(fallback_location: 'users/sign_in')
    end

    def new
      self.resource = resource_class.new(sign_in_params)
      clean_up_passwords(resource)
      respond_with(resource, serialize_options(resource))
      
    end

    def validate_credentials
      password_authenticable? ? validate_password : validate_otp
    end

    def validate_otp
      user = User.find_by(email: params[:email])
      otp = params[:otp]
      if user.present? && user.verify_otp(otp)
        sign_in(user)
        flash[:success] = 'Success'
        redirect_to current_user&.cm_role&.default_redirect_path || '/cm_admin/users'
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
      user.create_otp_request if user.present?
      respond_to do |format|
        flash[:success] = 'OTP is sent successfully'
        format.html { redirect_to sign_in_with_credentials_path(email: params[:email]) }
      end
    end

    def sign_in_with_credentials
      @email = params[:email]
    end

    def password_authenticable?
      CmAdmin.config.auth_method == :password
    end
  end
end
