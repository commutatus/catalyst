require "cm_admin/testing/dsl"
require "cm_admin/testing/paths"
require "cm_admin/testing/roles"

module CmAdmin
  module Testing
    # Plain methods with no RSpec dependency, so the same module can back other test frameworks.
    module Helpers
      include Warden::Test::Helpers

      # No keyword arguments here: Ruby would read `Invoice => %i[index]` as keywords.
      def cm_admin_role(permissions = {})
        Roles.build(permissions)
      end

      # Signs in the given user, or a new one. Without a role, the new user's role has every permission the
      # permissions screen could grant (all actions, `all` scope); `display_if` and `override_policy` still apply.
      def cm_admin_sign_in(user = nil, role: nil)
        user ||= CmAdmin::Testing.create_user(cm_role: role || CmAdmin::Testing.full_access_role)
        if role && user.cm_role != role
          user.cm_role = role
          # Only the role changes here, so the host app's other validations (a password still in memory, say) must not get in the way.
          user.save!(validate: false)
        end
        @cm_admin_signed_in_user = user
        login_as(user, scope: CmAdmin::Testing.warden_scope(user))
        user
      end

      # Every request a helper makes goes through here. A request that ends in an exception (a record
      # outside the policy scope is a 404) never stores the session, so the next one would arrive signed out.
      def cm_admin_request(verb, path, **options)
        user = @cm_admin_signed_in_user
        login_as(user, scope: CmAdmin::Testing.warden_scope(user)) if user
        public_send(verb, path, **options)
      end

      def cm_admin_path(model, action_name, record = nil)
        cm_model = Dsl.model(model)
        Paths.action(cm_model, Dsl.action(cm_model, action_name), record)
      end
    end
  end
end
