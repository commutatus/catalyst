module Catalyst
  module UI
    # Header and tbody of a nested form table (`nested_form_field ... display_type:
    # :table` or `:table_with_grid`). The rows are NestedFormTable::Row components
    # passed as the block; `action_columns` and `serial_numbers` must match what the
    # rows render (the nested_form_table and nested_form_row helpers share them).
    #
    # fields:         Catalyst::Models::FormField objects, one per column
    # title:          heading of the first column; defaults to that field's label
    # layout:         :table, or :grid for the table that can toggle to a grid of cards
    # action_columns: number of per-row action cells (drag handle, delete, clone)
    # serial_numbers: prepend a "Sl No." column (:table layout)
    # required:       field names whose header gets the required marker
    # drawer_urls:    field name => fetch url for the "+ Add" drawer button in the header
    # grid_active:    start the :grid layout in its grid view
    # grid_columns:   cards per row in the grid view
    # body_class:     class on the tbody, the insertion point for new rows
    module NestedFormTable
      class Component < Catalyst::ApplicationComponent
        LAYOUTS = %i[table grid].freeze

        def initialize(fields:, title: nil, layout: :table, action_columns: 0, serial_numbers: false,
          required: [], drawer_urls: {}, grid_active: false, grid_columns: nil, body_class: nil)
          @fields = fields || []
          @title = title
          @layout = validate_inclusion!(:layout, layout, LAYOUTS)
          @action_columns = action_columns
          @serial_numbers = serial_numbers
          @required = required.map(&:to_s)
          @drawer_urls = drawer_urls.transform_keys(&:to_s)
          @grid_active = grid_active
          @grid_columns = grid_columns
          @body_class = body_class
        end

        def grid?
          @layout == :grid
        end

        # The :table layout gives the action cells their own header; the :grid layout
        # stretches the first column's header over them instead.
        def action_header?
          !grid? && @action_columns.positive?
        end

        def serial_numbers?
          !grid? && @serial_numbers
        end

        def columns
          @columns ||= @fields.each_with_index.map do |field, index|
            next Catalyst::TableColumn.wrap(field) unless index.zero?

            Catalyst::TableColumn.wrap(field, label: first_column_label(field),
              html_attrs: (field.header_html_attrs || {}).merge(first_column_attrs))
          end
        end

        def table_html
          {class: ("grid-table" if grid? && @grid_active)}
        end

        def body_html
          {:class => class_names(("grid-template-column-#{@grid_columns}" if grid?), @body_class), "data-section" => "nested-form-body"}
        end

        def header_cell(column)
          return column.header_text if grid?

          name = column.name.to_s
          label = tag.span(column.header_text, class: ("required-label" if @required.include?(name)))
          drawer_url = @drawer_urls[name]
          tag.div(safe_join([label, (drawer_button(drawer_url) if drawer_url)]),
            class: ("nested-drawer-btn-container" if drawer_url))
        end

        private

        def first_column_label(field)
          @title.to_s.presence || field.label.to_s.presence || field.field_name.to_s.titleize
        end

        def first_column_attrs
          return {"data-action-title-pad" => @action_columns} unless grid?

          span = @action_columns + 1
          {"data-action-title-pad" => span, :colspan => span}
        end

        def drawer_button(url)
          tag.div(class: "drawer-btn p-0", data: {behaviour: "offcanvas", drawer_fetch_url: url}) do
            safe_join([tag.i(class: "fa-solid fa-plus"), " Add"])
          end
        end
      end
    end
  end
end
