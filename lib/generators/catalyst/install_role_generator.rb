require "rails/generators"

module Catalyst
  module Generators
    class InstallRoleGenerator < Rails::Generators::Base
      ROLE_COLUMN_TEMPLATES = %w[add_is_catalyst_ai_enabled_to_ct_roles add_is_sidekiq_enabled_to_ct_roles].freeze
      SEEDS_PATH = "db/seeds.rb".freeze
      GRANT_ADMIN_ACCESS = "Catalyst::Role.grant_admin_access!".freeze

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
        ::Catalyst::Role.grant_admin_access!
        puts "Created default role"
      end

      def add_admin_access_to_seeds
        create_file SEEDS_PATH unless File.exist?(seeds_file)
        return if File.read(seeds_file).include?(GRANT_ADMIN_ACCESS)

        append_to_file SEEDS_PATH, <<~RUBY

          # Gives the Admin role any permission it is missing on the registered models.
          #{GRANT_ADMIN_ACCESS}
        RUBY
      end

      private

      def seeds_file = File.join(destination_root, SEEDS_PATH)

      # The migrations ran in another process, so this one still has the schema from before them.
      def reset_column_information
        ActiveRecord::Base.connection_pool.schema_cache.clear!
        [::PaperTrail::Version, ::Catalyst::Role, ::Catalyst::Permission].each(&:reset_column_information)
      end
    end
  end
end
