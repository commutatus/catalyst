require 'rails/generators'

module CmAdmin
  module Generators
    class FileExportImprovementGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_migration
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/improve_file_export.rb", "db/migrate/#{timestamp}_improve_file_export.rb"
        rake 'db:migrate'
      end
    end
  end
end
