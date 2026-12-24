require "catalyst/testing/dsl_verifier"
require "catalyst/testing/records"
require "catalyst/testing/roles"

module Catalyst
  module Testing
    SWALLOWED_ERROR_MARKER = "ERR: Contact Support".freeze

    ENGINE_MODEL = /\ACatalyst::/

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

      # Catalyst's own suite tests the models the engine ships, and host apps have no factories for them.
      def host_models = models.reject { |ct_model| engine_model?(ct_model) }

      def engine_model?(ct_model) = ENGINE_MODEL.match?(ct_model.name)

      # Whether a list such as skip: covers something that goes by these names. An entry is a name or a Regexp.
      def listed?(patterns, *names)
        Array(patterns).any? { |pattern| names.any? { |name| pattern === name } }
      end

      def verify(ct_model, **)
        DslVerifier.new(ct_model, **).issues
      end

      def verify_all(**)
        models.flat_map { |ct_model| verify(ct_model, **) }
      end

      def create_role(name: nil)
        name ||= "Test role #{SecureRandom.hex(4)}"
        Records.create(:ct_role, name:) || ::Catalyst::Role.create!(name:)
      end

      def full_access_role = grant_full_access(create_role)

      # The user model belongs to the host app, so only its factory or fabricator knows how to build a valid one.
      def create_user(**attributes)
        factory = Catalyst.config.user_class.model_name.singular.to_sym
        unless Records.defined_for?(factory)
          raise ArgumentError, "No :#{factory} factory or fabricator to build a user with: define one, or pass a user to catalyst_sign_in"
        end

        Records.create(factory, **attributes)
      end

      def warden_scope(user)
        defined?(Devise) ? Devise::Mapping.find_scope!(user) : :user
      end

      def sign_in_redirect?(response)
        return false unless defined?(Devise) && response.redirect?

        path = URI(response.location).path
        Devise.mappings.values.any? { |mapping| path == "#{mapping.fullpath}/#{mapping.path_names[:sign_in]}" }
      end

      def grant_full_access(ct_role)
        permissions = models.each_with_object({}) do |ct_model, params|
          actions = ct_model.available_actions.map(&:name) - %w[create update]
          params[ct_model.name] = actions.index_with { {"is_checked" => "1", "scope_name" => "all"} }
        end
        Roles.grant(ct_role, permissions)
      end
    end
  end
end
