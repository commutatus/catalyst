module Catalyst
  module UI
    # The table_select form input: a RecordsTable whose checkboxes submit with the
    # form. Clicking a row toggles it, the header checkbox toggles every row and
    # the toolbar counts the picked rows (table-select Stimulus controller).
    #
    # With a fetch_url the rows load into a Turbo Frame from the signed
    # fetch_options endpoint, with a search box and the index pagination bar; rows
    # picked on other pages stay in the form as hidden inputs.
    #
    # input_name:       input name without the trailing [] ("order[product_ids]")
    # columns, records: what the inline table shows; ignored with a fetch_url
    # viewer:           user the columns' display_if is evaluated for
    # selected:         values that start selected
    # value_method:     read from each record for the submitted value
    # disabled:         renders the inputs disabled
    # input_html:       extra attributes for every row input, classes are appended
    # fetch_url:        signed fetch_options url the rows load from
    # dependent_fields: {fetch_config field => input name}; the table reloads when one changes
    module TableSelect
      class Component < Catalyst::ApplicationComponent
        def initialize(input_name:, columns: [], records: [], viewer: nil, selected: [], value_method: :id,
          disabled: false, input_html: {}, fetch_url: nil, dependent_fields: {})
          @input_name = input_name
          @columns = columns
          @records = records
          @viewer = viewer
          @selected = Array(selected).map(&:to_s).compact_blank
          @value_method = value_method
          @disabled = disabled
          @input_html = input_html
          @fetch_url = fetch_url
          @dependent_fields = dependent_fields || {}
        end

        def remote?
          @fetch_url.present?
        end

        def field_name
          "#{@input_name}[]"
        end

        def frame_id
          "#{@input_name.to_s.parameterize(separator: "_")}_table_select"
        end

        def wrapper_attrs
          attrs = {"data-controller" => "table-select"}
          return attrs unless remote?

          attrs.merge("data-table-select-fetch-url-value" => @fetch_url, "data-table-select-name-value" => field_name,
            "data-table-select-dependent-fields-value" => @dependent_fields.to_json)
        end

        def records_table
          Catalyst::UI::RecordsTable::Component.new(columns: @columns, records: @records, viewer: @viewer,
            input_name: @input_name, selected: @selected, value_method: @value_method, disabled: @disabled,
            input_html: @input_html, empty_message: "No records found")
        end
      end
    end
  end
end
