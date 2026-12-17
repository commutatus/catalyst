module Catalyst
  module UI
    module NestedFormTable
      # A nested form table: the header and tbody (this component) and its rows
      # (NestedFormTable::Row). Real field cells are inputs built from the form
      # builder in catalyst/main/_nested_form_fields; these previews use plain inputs.
      class ComponentPreview < ViewComponent::Preview
        Item = Struct.new(:id, :title, :quantity, :position) do
          def persisted? = true
        end

        # @param positionable toggle
        # @param deletable toggle
        # @param clonable toggle
        # @param serial_numbers toggle
        # @param required toggle
        def playground(positionable: true, deletable: true, clonable: false, serial_numbers: true, required: true)
          actions = {position: positionable, delete: deletable, clone: clonable}.select { |_action, on| on }.keys
          render_with_template(template: template, locals: {
            table: Component.new(fields:, title: "Line items", action_columns: actions.size, serial_numbers:,
              required: (required ? [:quantity] : []), body_class: "insert-cm-nested-position-1"),
            items:, actions:, allowed: ->(_item) { actions }, serial_numbers:
          })
        end

        # A row that may not use an action keeps an empty cell, so it stays under the right headers.
        def row_without_actions
          actions = %i[position delete]
          render_with_template(template: template, locals: {
            table: Component.new(fields:, action_columns: actions.size, serial_numbers: true),
            items:, actions:, allowed: ->(item) { (item.id == 2) ? [] : actions }, serial_numbers: true
          })
        end

        def with_drawer_button
          render_with_template(template: template, locals: {
            table: Component.new(fields:, drawer_urls: {title: "#fetch-drawer"}),
            items:, actions: [], allowed: ->(_item) { [] }, serial_numbers: false
          })
        end

        # The :grid layout stretches the first header over the action cells.
        def grid_layout
          actions = %i[delete]
          render_with_template(template: template, locals: {
            table: Component.new(fields:, layout: :grid, action_columns: actions.size, grid_columns: 6),
            items:, actions:, allowed: ->(_item) { actions }, serial_numbers: false
          })
        end

        private

        def template
          "catalyst/ui/nested_form_table/component_preview/rows"
        end

        def fields
          [Catalyst::Models::FormField.new(:title, :string), Catalyst::Models::FormField.new(:quantity, :integer)]
        end

        def items
          [Item.new(1, "Widget", 2, 1), Item.new(2, "Gadget", 5, 2)]
        end
      end
    end
  end
end
