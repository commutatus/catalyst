require 'devise/strategies/authenticatable'
module Devise
  module Strategies
    class CmAdminAuthenticatable < Authenticatable
      def valid?
        request.post? && identifier_value.present?
      end

      def authenticate!
        @user = CmAdmin.config.user_lookup.call(identifier_value)
        if @user&.can_access_admin_panel?
          success!
        else
          fail!("This account doesn't match our records. Please contact your admin for help.")
        end
      end

      def success!
        if CmAdmin.config.auth_method == :otp
          begin
            @user.create_otp_request
          rescue StandardError => e
            Rails.logger.error("CmAdmin: OTP delivery failed during sign-in: #{e.message}")
          end
        end

        if CmAdmin.config.auth_method == :custom
          super(@user)
        else
          redirect!("/sign_in_with_credentials?identifier=#{URI.encode_www_form_component(identifier_value)}")
        end
      end

      private

      def identifier_value
        params[:identifier].presence || params[:email].presence ||
          params.dig(:user, :identifier).presence || params.dig(:user, :email).presence
      end
    end
  end
end
