module CmAdmin
  module Actions
    class Import < Base
      FormResult = Struct.new(:action, :importer, :submit_button_text, :ar_object, keyword_init: true)

      def call
        model = controller.instance_variable_get(:@model)
        params[:ct_file_import][:associated_model_name] ||= model.name
        allowed_params = params.permit(ct_file_import: %i[associated_model_name associated_model_id import_file]).to_h
        file_import = ::CtFileImport.new(allowed_params[:ct_file_import])
        file_import.added_by = Current.user

        if model.importer.present?
          file_import.action_name = model.current_action&.formatted_name
          file_import.importer_class_name = model.importer.class_name
          file_import.import_type = model.importer.importer_type.to_s
        end

        file_import.save!
        Result.new(ar_object: file_import, success: controller.send(:has_valid_policy, file_import, 'show'))
      end

      def form
        import_action = CmAdmin::Models::Action.find_by(model, name: 'import')
        model.current_action = import_action
        ar_object = ::CtFileImport.new
        ar_object.associated_model_name = params[:associated_model_name] || model.name
        ar_object.associated_model_id = params[:associated_model_id]
        FormResult.new(action: import_action,
                       importer: model.importer,
                       submit_button_text: model.instance_variable_get(:@submit_button_text) || 'Import',
                       ar_object:)
      end
    end
  end
end
