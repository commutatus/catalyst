require "catalyst/testing/dsl_verifier"

module Catalyst
  module Testing
    SWALLOWED_ERROR_MARKER = "ERR: Contact Support".freeze

    class << self
      # Runs the block as if the action's display_if passed, for checks about permissions and rendering that use a record
      # built without knowing which state the action needs. update runs under edit's condition.
      def ignoring_display_if(ct_model, action)
        actions = [action, (ct_model.find_action("edit") if action.name == "update")].compact
        conditions = actions.map(&:display_if)
        actions.each { |entry| entry.display_if = ->(_record) { true } }
        yield
      ensure
        actions.zip(conditions).each { |entry, condition| entry.display_if = condition }
      end

      def models
        # A model's catalyst block only registers once its class has loaded.
        Rails.application.eager_load!
        Catalyst.initialize_pending_models
        Catalyst.config.catalyst_models.sort_by(&:name)
      end

      def verify(ct_model, **)
        DslVerifier.new(ct_model, **).issues
      end

      def verify_all(**)
        models.flat_map { |ct_model| verify(ct_model, **) }
      end

      def create_role(name: nil)
        name ||= "Test role #{SecureRandom.hex(4)}"
        return FactoryBot.create(:ct_role, name:) if factory?(:ct_role)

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

      def grant_full_access(ct_role)
        permissions = models.each_with_object({}) do |ct_model, params|
          actions = ct_model.available_actions.map(&:name) - %w[create update]
          params[ct_model.name] = actions.index_with { {"is_checked" => "1", "scope_name" => "all"} }
        end
        ct_role.update_permissions(permissions)
        ct_role.ct_permissions.reset
        ct_role
      end
    end
  end
end
