require "rails/generators"

module Catalyst
  module Generators
    class FileExportImprovementGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migration
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/improve_file_export.tt", "db/migrate/#{timestamp}_improve_file_export.rb"
        rake "db:migrate"
      end
    end
  end
end
