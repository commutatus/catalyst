require "rails/generators"

module Catalyst
  module Generators
    class InstallUserGroupsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def create_migration
        timestamp = Time.now
        %w[create_ct_user_groups create_join_table_ct_role_ct_user_group].each do |migration|
          template "migrations/#{migration}.tt", "db/migrate/#{timestamp.strftime("%Y%m%d%H%M%S")}_#{migration}.rb"
          timestamp += 2.seconds
        end
        rake "db:migrate"
      end

      def create_default_setting
        ::Catalyst::PlatformSetting.add_ct_default_settings
      end
    end
  end
end
