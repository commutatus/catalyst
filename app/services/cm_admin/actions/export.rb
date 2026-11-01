module CmAdmin
  module Actions
    class Export < Base
      Result = Struct.new(:file_export, :error)

      def call
        export_params = params.to_unsafe_h.slice(:select_all, :class_name, :associated_class_name, :parent_id, :child_records,
          :action_name, :table_source_method, :filters, :url, :selected_ids,
          :sort, :sort_column, :sort_direction, :sort_datatype, :columns)
        ::CtFileExport.validate_export_params!(export_params)
        associated_model_name = params[:associated_class_name].presence || params[:class_name]
        file_export = ::CtFileExport.create!(associated_model_name:, exported_by: Current.user, expires_at: DateTime.now + 1.day,
          params: export_params, action_name: "export", url: params[:url])
        Result.new(file_export:)
      rescue => e
        Airbrake.notify(e, {context: {params:}})
        Result.new(error: e)
      end
    end
  end
end
