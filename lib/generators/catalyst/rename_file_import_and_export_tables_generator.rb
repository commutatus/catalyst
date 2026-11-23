require "rails/generators"

module Catalyst
  module Generators
    class RenameFileImportAndExportTablesGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migration
        timestamp = Time.current.strftime("%Y%m%d%H%M%S")
        migration_file = "db/migrate/#{timestamp}_rename_file_import_and_export_tables.rb"
        template "migrations/rename_file_import_and_export_tables.tt", migration_file
        say "\nMigration created: #{migration_file}"
        say "Run `rails db:migrate`\n"
      end
    end
  end
end
