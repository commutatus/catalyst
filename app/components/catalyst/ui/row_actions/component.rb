module Catalyst
  module UI
    # The per-row "..." dropdown cell on index-style tables and card/kanban views.
    # The dropdown items are loaded lazily by the row-actions Stimulus controller.
    module RowActions
      class Component < Catalyst::ApplicationComponent
        def initialize(ct_model:, ar_object:, kanban: false)
          @ct_model = ct_model
          @ar_object = ar_object
          @kanban = kanban
        end

        def url
          if helpers.respond_to?(:ct_path)
            helpers.ct_path(:row_actions, @ct_model, @ar_object.id)
          else
            # Outside catalyst views (component specs, Lookbook) the route helper is
            # not mixed into the view context, so use the engine's url helpers directly.
            Catalyst::RouteHelper.ct_path(:row_actions, @ct_model, @ar_object.id)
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
