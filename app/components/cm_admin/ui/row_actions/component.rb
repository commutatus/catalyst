module CmAdmin
  module UI
    # The per-row "..." dropdown cell on index-style tables and card/kanban views.
    # The dropdown items are loaded lazily by the row-actions Stimulus controller.
    module RowActions
      class Component < CmAdmin::ApplicationComponent
        def initialize(cm_model:, ar_object:, kanban: false)
          @cm_model = cm_model
          @ar_object = ar_object
          @kanban = kanban
        end

        def url
          if helpers.respond_to?(:ct_path)
            helpers.ct_path(:row_actions, @cm_model, @ar_object.id)
          else
            # Outside cm_admin views (component specs, Lookbook) the route helper is
            # not mixed into the view context, so use the engine's url helpers directly.
            CmAdmin::RouteHelper.ct_path(:row_actions, @cm_model, @ar_object.id)
          end
        end

        def referrer
          helpers.request.fullpath
        end

        def kanban_value
          @kanban ? "true" : "false"
        end
      end
    end
  end
end
