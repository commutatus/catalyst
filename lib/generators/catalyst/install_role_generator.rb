require "rails/generators"

module Catalyst
  module Generators
    class InstallRoleGenerator < Rails::Generators::Base
      ROLE_COLUMN_TEMPLATES = %w[add_is_catalyst_ai_enabled_to_ct_roles add_is_sidekiq_enabled_to_ct_roles].freeze

      source_root File.expand_path("templates", __dir__)

      def create_migration
        generate "paper_trail:install" unless ActiveRecord::Base.connection.table_exists?(:versions)
        generate "migration",
          "CreateCtRoles name:string default_redirect_path:string created_by_id:bigint:index updated_by_id:bigint:index"
        generate "migration",
          "CreateCtPermissions action_name:string action_display_name:string ar_model_name:string scope_name:string ct_role:references"
        Catalyst::Upgrade::MigrationInstaller.install(ROLE_COLUMN_TEMPLATES, File.join(destination_root, "db/migrate"))
        rake "db:migrate"
        puts "Created migration"
      end

      def create_default_role
        reset_column_information
        initialize_catalyst_models

        role = ::Catalyst::Role.find_or_create_by!(name: "Admin")
        Catalyst.config.catalyst_models.each do |model|
          model.available_actions.each do |action|
            next if %w[custom_action_modal custom_action create update].include?(action.name)

            role.ct_permissions.where(ar_model_name: model.name, action_name: action.name).first_or_create!
          end
        end
        puts "Created default role"
      end

      private

      # The migrations ran in another process, so this one still has the schema from before them.
      def reset_column_information
        ActiveRecord::Base.connection_pool.schema_cache.clear!
        [::PaperTrail::Version, ::Catalyst::Role, ::Catalyst::Permission].each(&:reset_column_information)
      end

      # Models aren't registered while a generator runs (see Catalyst::Engine.excluded_process_running?).
      def initialize_catalyst_models
        Catalyst.pending_models.to_a.each do |entity, block|
          Catalyst.pending_models.delete(entity)
          Catalyst.initialize_model(entity, &block)
        end
      end
    end
  end
end
