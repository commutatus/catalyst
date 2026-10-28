require "rails/generators"

module CmAdmin
  module Generators
    class AddCmPermissionVersioningGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_permission_versioning_migration
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_cm_permission_versioning.tt", "db/migrate/#{timestamp}_add_cm_permission_versioning.rb"

        say "\n✅ Migration created!"
        say "⚙️run `rails db:migrate`\n"
      end
    end
  end
end
