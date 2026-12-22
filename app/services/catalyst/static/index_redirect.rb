module Catalyst
  module Static
    module IndexRedirect
      def self.call(current_user:)
        fallback_path = current_user.present? ? "#{Catalyst::Engine.mount_path}/users" : "/users/sign_in"
        current_user&.ct_role&.default_redirect_path || fallback_path
      end
    end
  end
end
