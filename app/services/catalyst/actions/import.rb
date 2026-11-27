module Catalyst
  module Actions
    class Import < Base
      def call
        params[:ct_file_import][:associated_model_name] ||= model.name
        allowed_params = params.permit(ct_file_import: %i[associated_model_name associated_model_id import_file]).to_h
        file_import = ::Catalyst::FileImport.new(allowed_params[:ct_file_import])
        file_import.added_by = ::Current.user

        if model.importer.present?
          file_import.action_name = model.current_action&.formatted_name
          file_import.importer_class_name = model.importer.class_name
          file_import.import_type = model.importer.importer_type.to_s
        end

        file_import.save!
        html = if Catalyst::Authorization.allowed?(file_import.class.name, file_import, "show")
          {redirect_to: catalyst.ct_show_ct_file_import_path(file_import.id), flash: {success: "Your import is queued, it will be processed soon!"}}
        else
          {redirect_back_or_to: ct_path(:index, model), flash: {success: "Your import is successfully queued."}}
        end
        respond(html:)
      end
    end
  end
end
