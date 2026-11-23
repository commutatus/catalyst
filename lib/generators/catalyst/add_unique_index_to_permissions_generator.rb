require "rails/generators"

module Catalyst
  module Generators
    class AddUniqueIndexToPermissionsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_unique_index_migration
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_unique_index_to_cm_permissions.tt", "db/migrate/#{timestamp}_add_unique_index_to_cm_permissions.rb"

        say "\n✅ Migration complete!"
        say "⚙️run `rails db:migrate`\n"
      end
    end
  end
end
