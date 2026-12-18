module Catalyst
  module Actions
    module Helpers
      module ImportPage
        private

        def render_import_page(file_import, **options)
          import_action = Catalyst::Models::Action.find_by(model, name: "import")
          model.current_action = import_action
          assign_instance_variable(:@current_action, import_action)
          assign_instance_variable(:@action, import_action)
          assign_instance_variable(:@importer, model.importer)
          assign_instance_variable(:@submit_button_text, model.instance_variable_get(:@submit_button_text) || "Import")
          assign_instance_variable(:@ar_object, file_import)
          respond(html: {render: "/catalyst/main/import", **options})
        end
      end
    end
  end
end
