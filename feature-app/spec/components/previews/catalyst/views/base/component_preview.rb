module Catalyst
  module Views
    module Base
      # Rendered inside the index-page chrome by default (see the component_preview
      # layout) since the table styles are scoped to the page wrappers. Each preview
      # lists an in-memory array, the source a dashboard table without a model uses.
      #
      # @display page index
      class ComponentPreview < ViewComponent::Preview
        Row = Struct.new(:id, :title, :status, :email, :created_on)

        # @param selectable toggle
        # @param paginated toggle
        # @param empty toggle
        def playground(selectable: true, paginated: true, empty: false)
          rows = empty ? [] : records * 8
          render_view(rows:, per_page: 10, context: context(
            selectable:, bulk_actions: (selectable ? [:publish] : []), empty_message: "No records found",
            records_name: "Manifest Items", paginate: (paginated ? :always : :never)
          ))
        end

        # The associated index (has_many tab) wraps the same table in
        # `.ct-index-page.associated-index`.
        #
        # @display page associated
        def associated_index
          render_view(context: context(selectable: true, bulk_actions: [:publish], records_name: "Manifest Items",
            turbo_frame: "associated_records"))
        end

        def hidden_column
          render_view(context: context(selected_columns: columns.first(3), hidden_columns: [columns.last]))
        end

        def empty_state
          render_view(rows: [], context: context(empty_message: "No records found"))
        end

        # Dashboard table widgets render on `.ct-dashboard-page`, and only show a
        # pagination bar when there is more than one page.
        #
        # @display page dashboard
        def dashboard_style_hash_columns
          hash_columns = [
            {field: :title, label: "Title", field_type: :string},
            {field: :status, label: "Status", field_type: :badge,
             badge_class: {draft: "ct-badge-yellow", live: "ct-badge-green", archived: "ct-badge-gray"}},
            {field: :created_on, label: "Created", field_type: :date}
          ]
          render_view(columns: hash_columns, context: context(empty_message: "No records found",
            turbo_frame: "dashboard_records", paginate: :when_multiple_pages))
        end

        private

        def render_view(context:, columns: self.columns, rows: records, per_page: 20)
          view = Catalyst::Models::Views::Base.new(name: "manifest_items", source: -> { rows }, per_page:)
          view.columns = columns
          render Component.new(view:, result: view.load(params: {}, context:), context:)
        end

        def context(**)
          Catalyst::Models::Views::Context.new(record_link: ->(record, _column) { "#row-#{record.id}" }, **)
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
