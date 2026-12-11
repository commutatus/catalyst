require "sidekiq/web"
require "sidekiq/cron/web"

module Catalyst
  class SidekiqWeb
    PERMISSION_MODEL = "Sidekiq".freeze
    PERMISSION_ACTION = "access_dashboard".freeze

    class << self
      def authorized?(user)
        return false if user.nil?
        return user.can_access_sidekiq? if user.respond_to?(:can_access_sidekiq?)
        return false unless user.respond_to?(:ct_role) && user.ct_role

        user.ct_role.ct_permissions.exists?(ar_model_name: PERMISSION_MODEL, action_name: PERMISSION_ACTION)
      end

      def call(env)
        warden = env["warden"]
        return access_denied if warden.nil?

        scope = Devise::Mapping.find_scope!(Catalyst.config.user_class)
        # Signed-out users are thrown to Devise's failure app, which redirects them to sign in.
        user = warden.authenticate!(scope:)
        return access_denied unless authorized?(user)

        Sidekiq::Web.call(env)
      end

      private

      def access_denied
        [302, {"location" => "#{Catalyst::Engine.mount_path}/access-denied"}, []]
      end
    end
  end
end
