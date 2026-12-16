module Catalyst
  # Included in each admin controller too, because a host app can replace Catalyst::ApplicationController.
  module RequiresAuthentication
    extend ActiveSupport::Concern

    included do
      before_action :catalyst_authenticate!
    end

    private

    def catalyst_authenticate!
      return if Catalyst.config.allow_unauthenticated

      hook = Catalyst.config.authenticate_with
      return instance_exec(&hook) if hook.is_a?(Proc)
      return send(hook) if hook.present? && respond_to?(hook, true)

      raise Catalyst::AuthenticationNotConfiguredError, <<~MESSAGE.squish
        Catalyst has no way to authenticate requests: #{self.class.name} doesn't define #{hook.inspect}.
        Run `rails g catalyst:add_authentication`, or set `config.authenticate_with` in config/initializers/catalyst.rb
        to the method or proc that signs users in. Set `config.allow_unauthenticated = true` only if the admin is meant to be public.
      MESSAGE
    end
  end
end
