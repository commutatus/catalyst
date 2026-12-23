module Catalyst
  module Static
    module IndexRedirect
      class << self
        def call(current_user:)
          return "/users/sign_in" if current_user.blank?

          current_user.try(:ct_role)&.default_redirect_path || "#{Catalyst::Engine.mount_path}/#{fallback_route_key(current_user)}"
        end

        private

        def fallback_route_key(user)
          return "users" if Catalyst::Model.find_by(name: Catalyst.config.user_class.name)

          first_permitted_model(user)&.route_key || "users"
        end

        def first_permitted_model(user)
          Catalyst::Authorization.load_permissions(user)
          Catalyst.config.catalyst_models.find do |model|
            model.visible_on_sidebar && Catalyst::Authorization.allowed?(model.name, model.ar_model, :index)
          end
        end
      end
    end
  end
end
