require "devise/strategies/authenticatable"
module Devise
  module Strategies
    class CatalystAuthenticatable < Authenticatable
      def valid?
        request.post? && identifier_value.present?
      end

      def authenticate!
        @user = Catalyst.config.user_lookup.call(identifier_value)
        if @user&.can_access_admin_panel?
          success!
        else
          fail!("This account doesn't match our records. Please contact your admin for help.")
        end
      end

      def success!
        if Catalyst.config.auth_method == :otp
          begin
            Catalyst::OtpRequest.generate!(user: @user, delivery_channel: Catalyst::OtpRequest.delivery_channel_for(identifier_value))
          rescue => e
            Rails.logger.error("Catalyst: failed to create OTP request during sign-in: #{e.message}")
          end
        end

        if Catalyst.config.auth_method == :custom
          super(@user)
        else
          encoded_identifier = URI.encode_www_form_component(identifier_value)
          redirect!("/sign_in_with_credentials?identifier=#{encoded_identifier}&email=#{encoded_identifier}")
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
