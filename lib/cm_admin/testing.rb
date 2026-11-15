require "cm_admin/testing/config_verifier"

module CmAdmin
  # Test support shipped to host apps. Nothing here is loaded in production:
  # require "cm_admin/testing" (or "cm_admin/testing/rspec") from the test suite.
  module Testing
    SWALLOWED_ERROR_MARKER = "ERR: Contact Support".freeze

    class << self
      def models
        # A model's cm_admin block only registers once its class has loaded.
        Rails.application.eager_load!
        CmAdmin.initialize_pending_models
        CmAdmin.config.cm_admin_models.sort_by(&:name)
      end

      def verify(cm_model, **)
        ConfigVerifier.new(cm_model, **).issues
      end

      def verify_all(**)
        models.flat_map { |cm_model| verify(cm_model, **) }
      end

      # Gives the role every action on every configured model, with the "all" scope.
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
