module Catalyst
  module OtpSessions
    extend ActiveSupport::Concern

    def validate_email
      warden.authenticate!(:catalyst_authenticatable)
    end

    def new
      self.resource = resource_class.new
      clean_up_passwords(resource)
      respond_with(resource, serialize_options(resource))
    end

    def validate_credentials
      case Catalyst.config.auth_method
      when :password then validate_password
      when :otp then validate_otp
      else raise NotImplementedError, "Override validate_credentials in your host app for custom auth methods"
      end
    end

    def validate_otp
      result = Catalyst::Auth::AuthenticateOtp.call(identifier: identifier_value, otp: params[:otp])
      if result[:success]
        user = result[:user]
        sign_in_and_remember_for_native_app(user)
        flash[:success] = "Logged in successfully"
        update_last_active_at(user)
        after_successful_sign_in(user)
        redirect_to after_sign_in_redirect_path(user)
      else
        flash[:alert] = result[:errors].join(", ")
        redirect_back(fallback_location: sign_in_with_credentials_path(identifier: identifier_value))
      end
    end

    def validate_password
      result = Catalyst::Auth::AuthenticatePassword.call(identifier: identifier_value, password: params[:password])
      if result[:success]
        user = result[:user]
        sign_in_and_remember_for_native_app(user)
        flash[:success] = "Logged in successfully"
        update_last_active_at(user)
        after_successful_sign_in(user)
        redirect_to after_sign_in_redirect_path(user)
      else
        flash[:alert] = result[:errors].join(", ")
        redirect_back(fallback_location: sign_in_with_credentials_path(identifier: identifier_value))
      end
    end

    def resend_otp
      result = Catalyst::Auth::RequestOtp.call(identifier: identifier_value)
      if result[:success]
        flash[:success] = "OTP has been resent."
      else
        flash[:alert] = result[:errors].join(", ")
      end
      redirect_back(fallback_location: sign_in_with_credentials_path(identifier: identifier_value))
    end

    def sign_in_with_credentials
      @identifier = params[:identifier].presence || params[:email]
    end

    private

    def find_user_by_identifier
      Catalyst.config.user_lookup.call(identifier_value)
    end

    def identifier_value
      params[:identifier].presence || params[:email].presence
    end

    def update_last_active_at(user)
      return unless user.has_attribute?(:last_active_at)
      return if user.last_active_at&.to_date == Date.today

      user.update(last_active_at: Time.current)
    end

    def sign_in_and_remember_for_native_app(user)
      user.remember_me = true if hotwire_native_app? && user.respond_to?(:remember_me=)
      sign_in(user)
    end

    def after_successful_sign_in(user)
    end

    def after_sign_in_redirect_path(user)
      stored_location_for(resource_name) || user.ct_role&.default_redirect_path || Catalyst::Engine.mount_path
    end
  end
end
