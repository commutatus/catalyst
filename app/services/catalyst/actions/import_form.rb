module Catalyst
  module Actions
    class ImportForm < Base
      include Helpers::ImportPage

      def call
        file_import = ::Catalyst::FileImport.new
        file_import.associated_model_name = params[:associated_model_name] || model.name
        file_import.associated_model_id = params[:associated_model_id]
        render_import_page(file_import)
      end
    end
  end
end
