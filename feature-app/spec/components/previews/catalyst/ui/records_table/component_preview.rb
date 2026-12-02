module Catalyst
  module UI
    module RecordsTable
      # Rendered inside the index-page chrome by default (see the component_preview
      # layout) since the table styles are scoped to the page wrappers.
      #
      # @display page index
      class ComponentPreview < ViewComponent::Preview
        Row = Struct.new(:id, :title, :status, :email, :created_on)

        # @param selectable toggle
        # @param paginated toggle
        # @param empty toggle
        def playground(selectable: true, paginated: true, empty: false)
          rows = empty ? [] : records
          render Component.new(columns:, records: rows, selectable:,
            bulk_actions: selectable, empty_message: "No records found",
            record_link: ->(record, _column) { "#row-#{record.id}" },
            info_count: "#{rows.size} Manifest Items found",
            pagination: (Pagination::Component.new(pagy:) if paginated))
        end

        # The associated index (has_many tab) wraps the same table in
        # `.ct-index-page.associated-index`.
        #
        # @display page associated
        def associated_index
          render Component.new(columns:, records:, selectable: true, bulk_actions: true,
            record_link: ->(record, _column) { "#row-#{record.id}" },
            info_count: "#{records.size} Manifest Items found",
            pagination: Pagination::Component.new(pagy:, turbo_frame: "associated_records"))
        end

        def hidden_column
          render Component.new(columns:, records:, hidden_columns: [columns.last])
        end

        def empty_state
          render Component.new(columns:, records: [], empty_message: "No records found")
        end

        # Dashboard table widgets render on `.ct-dashboard-page`, and
        # only pass a pagination bar when there is more than one page.
        #
        # @display page dashboard
        def dashboard_style_hash_columns
          hash_columns = [
            {field: :title, label: "Title", field_type: :string},
            {field: :status, label: "Status", field_type: :badge,
             badge_class: {draft: "ct-badge-yellow", live: "ct-badge-green", archived: "ct-badge-gray"}},
            {field: :created_on, label: "Created", field_type: :date}
          ]
          render Component.new(columns: hash_columns, records:, empty_message: "No records found",
            pagination: Pagination::Component.new(pagy:, turbo_frame: "dashboard_records"))
        end

        # The table as a form input (`form_field ..., input_type: :table_select`): click
        # a row to select it, and the checked inputs submit with the form.
        #
        # @display page form
        # @param multiple toggle
        # @param disabled toggle
        def form_input(multiple: true, disabled: false)
          render Component.new(columns:, records:, input_name: "order[item_ids]", multiple:, disabled:,
            selected: 2, empty_message: "No records found")
        end

        # @display page form
        def form_input_single_selection
          render Component.new(columns:, records:, input_name: "order[item_id]", multiple: false)
        end

        private

        def pagy
          Pagy.new(count: 23, page: 1, items: 20)
        end

        def columns
          [
            Catalyst::Models::Column.new("title", field_type: :string, header: "Title"),
            Catalyst::Models::Column.new("status", field_type: :badge, header: "Status",
              badge_class: {draft: "ct-badge-yellow", live: "ct-badge-green", archived: "ct-badge-gray"}),
            Catalyst::Models::Column.new("email", field_type: :link_to_email, header: "Email"),
            Catalyst::Models::Column.new("created_on", field_type: :date, header: "Created")
          ]
        end

        def records
          [
            Row.new(1, "Quarterly report", "draft", "reports@example.com", "2026-10-01"),
            Row.new(2, "Team announcement", "live", "team@example.com", "2026-10-14"),
            Row.new(3, "Archived memo", "archived", "memo@example.com", "2026-11-02")
          ]
        end
      end
    end
  end
end
