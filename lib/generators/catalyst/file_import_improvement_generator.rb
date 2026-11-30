require "rails/generators"

module Catalyst
  module Generators
    class FileImportImprovementGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migration
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/improve_file_import.tt", "db/migrate/#{timestamp}_improve_file_import.rb"

        puts "\n✅ Migration created!"
        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
