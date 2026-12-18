module Catalyst
  module Actions
    class Import < Base
      include Helpers::ImportAuthorization
      include Helpers::ImportPage

      def call
        import_params = params.permit(ct_file_import: %i[associated_model_id import_file]).to_h.fetch(:ct_file_import, {})
        record = authorize_import!(member_import? ? params[:id] : import_params[:associated_model_id])
        file_import = ::Catalyst::FileImport.new(import_params)
        file_import.associated_model_id = record&.id
        file_import.associated_model_name = model.name
        file_import.added_by = ::Current.user

        if model.importer.present?
          file_import.action_name = model.current_action&.formatted_name
          file_import.importer_class_name = model.importer.class_name
          file_import.import_type = model.importer.importer_type.to_s
        end

        return render_rejected_import(file_import) unless file_import.save

        html = if Catalyst::Authorization.allowed?(file_import.class.name, file_import, "show")
          {redirect_to: catalyst.ct_show_ct_file_import_path(file_import.id), flash: {success: "Your import is queued, it will be processed soon!"}}
        else
          {redirect_back_or_to: ct_path(:index, model), flash: {success: "Your import is successfully queued."}}
        end
        respond(html:)
      end

      private

      # Shows the errors on a new record, as the form can't preview an attachment that wasn't saved.
      def render_rejected_import(rejected)
        file_import = ::Catalyst::FileImport.new(rejected.slice(:associated_model_name, :associated_model_id))
        file_import.errors.copy!(rejected.errors)
        render_import_page(file_import, status: :unprocessable_entity)
      end
    end
  end
end
