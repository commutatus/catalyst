module CmAdmin
  module Actions
    class ImportForm < Base
      def call
        import_action = CmAdmin::Models::Action.find_by(model, name: "import")
        model.current_action = import_action
        ar_object = ::CtFileImport.new
        ar_object.associated_model_name = params[:associated_model_name] || model.name
        ar_object.associated_model_id = params[:associated_model_id]
        assign_instance_variable(:@current_action, import_action)
        assign_instance_variable(:@action, import_action)
        assign_instance_variable(:@importer, model.importer)
        assign_instance_variable(:@submit_button_text, model.instance_variable_get(:@submit_button_text) || "Import")
        assign_instance_variable(:@ar_object, ar_object)
        respond(html: {render: "/cm_admin/main/import"})
      end
    end
  end
end
