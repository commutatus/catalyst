module Devise
  module Models
    module CatalystAuthenticatable
      extend ActiveSupport::Concern

      # Devise checks this at sign-in and on every request, so revoking access also ends open sessions.
      def active_for_authentication?
        super && can_access_admin_panel?
      end

      def inactive_message
        return super if can_access_admin_panel?

        "This account doesn't match our records. Please contact your admin for help."
      end
    end
  end
end
