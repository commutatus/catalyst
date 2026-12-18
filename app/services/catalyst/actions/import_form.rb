module Catalyst
  module Actions
    class ImportForm < Base
      include Helpers::ImportAuthorization
      include Helpers::ImportPage

      def call
        record = authorize_import!(params[:associated_model_id])
        file_import = ::Catalyst::FileImport.new
        file_import.associated_model_name = model.name
        file_import.associated_model_id = record&.id
        render_import_page(file_import)
      end
    end
  end
end
