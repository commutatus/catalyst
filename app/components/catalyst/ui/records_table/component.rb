module Catalyst
  module UI
    # The records table used by the index page, the associated index, dashboard
    # table widgets and the table_select form input: UI::Table with the table-info
    # section above it, the selection and row-action columns, and the pagination bar
    # below it. Page-specific behaviour (first-column link, per-row actions) is
    # injected as lambdas or the cm model.
    #
    # columns:        Catalyst::Models::Column/Field objects or dashboard-style hashes
    # records:        rows to render
    # viewer:         user the columns' display_if is evaluated for (Current.user)
    # selectable:     render the bulk-action checkbox column
    # bulk_actions:   emits data-bulk-actions="present" so the sticky-column styles
    #                 shift for the checkbox column (actual bulk actions, not export)
    # hidden_columns: columns kept in the DOM but hidden for the manage-columns feature
    # actions_model:  Catalyst::Model powering the per-row actions dropdown; nil hides it
    # record_link:    lambda (record, raw_column) -> href or nil; wraps the first cell in a link
    # link_text:      lambda (record, raw_column) -> text; defaults to the formatted cell value
    # empty_message:  colspan row rendered when records is empty; nil leaves tbody empty
    # info_count:     table-info-section count text ("23 Users found"); nil skips the section
    # bulk_action_bar: lambda -> html for the hidden bulk-action bar (bulk_action_items)
    # pagination:     Catalyst::UI::Pagination::Component rendered under the table; nil renders none
    #
    # As a form input the selection column submits with the form instead of driving
    # bulk actions, and clicking a row selects it (table-select Stimulus controller):
    #
    # input_name:     input name without the trailing [] ("order[product_ids]");
    #                 giving one turns the table into a form input
    # selected:       values that start selected
    # multiple:       checkboxes and a select-all header, or radio buttons
    # value_method:   read from each record for the submitted value
    # disabled:       renders the inputs disabled
    # input_html:     extra attributes for every row input, classes are appended
    module RecordsTable
      class Component < Catalyst::ApplicationComponent
        def initialize(columns:, records:, viewer: nil, selectable: false, bulk_actions: false, hidden_columns: [],
          actions_model: nil, record_link: nil, link_text: nil, empty_message: nil,
          info_count: nil, bulk_action_bar: nil, pagination: nil,
          input_name: nil, selected: [], multiple: true, value_method: :id, disabled: false, input_html: {},
          fetch_url: nil, dependent_fields: {})
          @columns = columns || []
          @records = records || []
          @viewer = viewer
          @selectable = selectable
          @bulk_actions = bulk_actions
          @hidden_columns = hidden_columns || []
          @actions_model = actions_model
          @record_link = record_link
          @link_text = link_text
          @empty_message = empty_message
          @info_count = info_count
          @bulk_action_bar = bulk_action_bar
          @pagination = pagination
          @input_name = input_name
          @selected = Array(selected).map(&:to_s)
          @multiple = multiple
          @value_method = value_method
          @disabled = disabled
          @input_html = (input_html || {}).to_h
          @fetch_url = fetch_url
          @dependent_fields = dependent_fields || {}
        end

        # Remote row fetching (table_select with a fetch_config): the table ships
        # empty and the table-select Stimulus controller fills it from the
        # signed fetch_options URL.
        def remote?
          @fetch_url.present?
        end

        def form_input?
          @input_name.present?
        end

        def field_attrs
          attrs = {"data-controller" => "table-select"}
          return attrs unless remote?

          attrs.merge(
            "data-table-select-fetch-url-value" => @fetch_url,
            "data-table-select-dependent-fields-value" => @dependent_fields.to_json,
            "data-table-select-input-name-value" => input_name,
            "data-table-select-multiple-value" => multiple?,
            "data-table-select-input-attrs-value" => remote_input_attrs.to_json
          )
        end

        # The extra attrs (ct_id, ct_required, custom data/classes) that generated
        # remote row inputs must carry — the same extras row_input_attrs applies.
        def remote_input_attrs
          extra = @input_html.except(:class, "class", :data, "data")
          (@input_html[:data] || @input_html["data"] || {}).each { |key, data| extra["data-#{key.to_s.dasherize}"] = data }
          extra.merge(disabled: @disabled)
        end

        # The selection column drives bulk actions and export on index pages.
        def bulk_select?
          @selectable && !form_input?
        end

        def multiple?
          @multiple
        end

        def input_name
          multiple? ? "#{@input_name}[]" : @input_name
        end

        def select_all?
          bulk_select? || multiple?
        end

        def select_all_attrs
          return {"data-behaviour" => "bulk-action-select-all", :title => "Select"} if bulk_select?

          {"data-table-select-target" => "all", "data-action" => "change->table-select#toggleAll",
           :title => "Select all", :disabled => @disabled}
        end

        def row_attrs(record)
          attrs = {:id => row_id(record), "data-ct-entity-id" => record.try(:id)}
          attrs["data-action"] = "click->table-select#toggle" if form_input?
          attrs
        end

        def row_input_attrs(record)
          unless form_input?
            return {:type => "checkbox", :class => "check check-sm", :title => "Select",
                    "data-behaviour" => "bulk-action-checkbox", "data-ar-object-id" => record.try(:id)}
          end

          extra = @input_html.except(:class, "class", :data, "data")
          (@input_html[:data] || @input_html["data"] || {}).each { |key, data| extra["data-#{key.to_s.dasherize}"] = data }
          extra.merge(
            :type => multiple? ? "checkbox" : "radio", :name => input_name, :value => record_value(record),
            :checked => selected?(record), :disabled => @disabled, :title => "Select",
            :class => class_names(multiple? ? "check check-sm" : "radio", @input_html[:class] || @input_html["class"]),
            "data-table-select-target" => "input", "data-action" => "change->table-select#sync"
          )
        end

        def info_section?
          @info_count.present? || @bulk_action_bar.present?
        end

        def info_section_class
          class_names("table-info-section", "with-bulk-actions": @bulk_action_bar.present?)
        end

        def selectable?
          @selectable || form_input?
        end

        def actions?
          @actions_model.present?
        end

        def bulk_actions_attribute
          (@bulk_actions || form_input?) ? "present" : "false"
        end

        # The checkbox column is there for export too, so the frozen-column styles
        # key off this rather than the bulk actions.
        def selectable_attribute
          selectable? ? "true" : "false"
        end

        def visible_columns
          @visible_columns ||= @columns.filter_map do |column|
            wrapped = Catalyst::TableColumn.wrap(column, hidden: @hidden_columns.include?(column),
              html_attrs: {"data-column-name" => column_name(column)})
            wrapped if wrapped.visible_to?(@viewer)
          end
        end

        # Only the first column links to the record.
        def record_link_url(record, column, index)
          @record_link&.call(record, column.source) if index.zero?
        end

        # A link_text lambda that returns nothing falls back to the url, not the formatted value.
        def record_link_text(record, column, url)
          @link_text.call(record, column.source).presence || url if @link_text && url.present?
        end

        # Dashboard widgets can render non-AR rows (arrays, hashes), so the id is optional.
        def row_id(record)
          "row-#{record.id}" if record.respond_to?(:id) && record.id
        end

        private

        def record_value(record)
          record.public_send(@value_method)
        end

        def selected?(record)
          @selected.include?(record_value(record).to_s)
        end

        def column_name(column)
          column.is_a?(Hash) ? (column[:field_name] || column[:field]) : column.field_name
        end
      end
    end
  end
end
