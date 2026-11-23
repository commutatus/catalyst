require "catalyst/testing/dsl_verifier"

module Catalyst
  module Testing
    SWALLOWED_ERROR_MARKER = "ERR: Contact Support".freeze

    class << self
      def models
        # A model's catalyst block only registers once its class has loaded.
        Rails.application.eager_load!
        Catalyst.initialize_pending_models
        Catalyst.config.cm_admin_models.sort_by(&:name)
      end

      def verify(cm_model, **)
        DslVerifier.new(cm_model, **).issues
      end

      def verify_all(**)
        models.flat_map { |cm_model| verify(cm_model, **) }
      end

      def create_role(name: nil)
        name ||= "Test role #{SecureRandom.hex(4)}"
        return FactoryBot.create(:cm_role, name:) if factory?(:cm_role)

        ::Catalyst::Role.create!(name:)
      end

      def full_access_role = grant_full_access(create_role)

      # The user model belongs to the host app, so only its factory knows how to build a valid one.
      def create_user(**attributes)
        factory = Catalyst.config.user_class.model_name.singular.to_sym
        unless factory?(factory)
          raise ArgumentError, "No :#{factory} factory to build a user with: define one, or pass a user to catalyst_sign_in"
        end

        FactoryBot.create(factory, **attributes)
      end

      def warden_scope(user)
        defined?(Devise) ? Devise::Mapping.find_scope!(user) : :user
      end

      def sign_in_redirect?(response)
        return false unless defined?(Devise) && response.redirect?

        path = URI(response.location).path
        Devise.mappings.values.any? { |mapping| path == "#{mapping.fullpath}/#{mapping.path_names[:sign_in]}" }
      end

      def factory?(name)
        defined?(FactoryBot) && FactoryBot.factories.registered?(name)
      end

      def grant_full_access(cm_role)
        permissions = models.each_with_object({}) do |cm_model, params|
          actions = cm_model.available_actions.map(&:name) - %w[create update]
          params[cm_model.name] = actions.index_with { {"is_checked" => "1", "scope_name" => "all"} }
        end
        cm_role.update_permissions(permissions)
        cm_role.cm_permissions.reset
        cm_role
      end
    end
  end
end
