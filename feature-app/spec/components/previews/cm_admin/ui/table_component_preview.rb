module CmAdmin
  module UI
    class TableComponentPreview < ViewComponent::Preview
      Row = Struct.new(:id, :title, :status, :email, :created_on)

      # @param selectable toggle
      # @param empty toggle
      def playground(selectable: true, empty: false)
        render TableComponent.new(columns:, records: empty ? [] : records, selectable:,
          bulk_actions: selectable, empty_message: "No records found",
          record_link: ->(record, _column) { "#row-#{record.id}" })
      end

      # Table composed with the surrounding index-page chrome: info section and
      # pagination bar, as rendered by cm_admin/main/_table.
      def index_page
        render_with_template(locals: {
          columns:,
          records:,
          pagy: Pagy.new(count: 23, page: 1, items: 20)
        })
      end

      def hidden_column
        render TableComponent.new(columns:, records:, hidden_columns: [columns.last])
      end

      def empty_state
        render TableComponent.new(columns:, records: [], empty_message: "No records found")
      end

      def dashboard_style_hash_columns
        hash_columns = [
          {field: :title, label: "Title", field_type: :string},
          {field: :status, label: "Status", field_type: :badge,
           badge_class: {draft: "cm-badge-yellow", live: "cm-badge-green", archived: "cm-badge-gray"}},
          {field: :created_on, label: "Created", field_type: :date}
        ]
        render TableComponent.new(columns: hash_columns, records:, empty_message: "No records found")
      end

      private

      def columns
        [
          CmAdmin::Models::Column.new("title", field_type: :string, header: "Title"),
          CmAdmin::Models::Column.new("status", field_type: :badge, header: "Status",
            badge_class: {draft: "cm-badge-yellow", live: "cm-badge-green", archived: "cm-badge-gray"}),
          CmAdmin::Models::Column.new("email", field_type: :link_to_email, header: "Email"),
          CmAdmin::Models::Column.new("created_on", field_type: :date, header: "Created")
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
