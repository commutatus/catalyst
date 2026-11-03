require "rails/generators"

module CmAdmin
  module Generators
    class InstallUserGroupsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def create_migration
        generate "migration", "CreateCmUserGroup name:string"
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_join_table_cm_role_cm_user_group.tt",
          "db/migrate/#{timestamp}_create_join_table_cm_role_cm_user_group.rb"
        rake "db:migrate"
      end

      def create_default_setting
        ::CmPlatformSetting.add_cm_default_settings
      end
    end
  end
end
