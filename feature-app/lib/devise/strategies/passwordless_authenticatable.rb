require 'devise/strategies/authenticatable'
module Devise
  module Strategies
    class PasswordlessAuthenticatable < Authenticatable
      def authenticate!
        user = User.find_by(email: params[:user][:email])
        return fail!('This email doesn’t match our records. Please contact your admin for help.') unless user.present? && user.can_access_admin_panel?

        redirect!('/sign_in_with_credentials?email=' + user.email)
      end
    end
  end
end
Warden::Strategies.add(:passwordless_authenticatable, Devise::Strategies::PasswordlessAuthenticatable)
