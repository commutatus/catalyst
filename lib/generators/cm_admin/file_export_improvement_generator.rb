require 'rails/generators'

module CmAdmin
  module Generators
    class FileExportImprovementGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_migration
        generate 'migration',
                 'AddModelIdToFileExport associated_model_id:integer action_name:string url:string'
        rake 'db:migrate'
      end
    end
  end
end
