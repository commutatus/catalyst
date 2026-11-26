require "rails/generators"

module Catalyst
  module Generators
    class InstallRoleGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def create_migration
        generate "migration", "CreateCtRoles name:string default_redirect_path:string"
        generate "migration",
          "CreateCtPermissions action_name:string action_display_name:string ar_model_name:string scope_name:string ct_role:references"
        rake "db:migrate"
        puts "Created migration"
      end

      def create_default_role
        ::Catalyst::Role.create(name: "Admin")
        Catalyst.config.catalyst_models.each do |model|
          model.available_actions.each do |action|
            next if %w[custom_action_modal custom_action create update].include?(action.name)

            ::Catalyst::Role.find_by(name: "Admin").cm_permissions.where(ar_model_name: model.name, action_name: action.name).first_or_create!
          end
        end
        puts "Created default role"
      end
    end
  end
end
