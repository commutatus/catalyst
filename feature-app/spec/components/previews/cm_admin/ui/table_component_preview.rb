module CmAdmin
  module UI
    class TableComponentPreview < ViewComponent::Preview
      Row = Struct.new(:id, :title, :status, :created_on)

      def playground(selectable: true, empty: false)
        render TableComponent.new(columns: columns, records: empty ? [] : records, selectable:,
          bulk_actions: selectable, empty_message: "No records found",
          record_link: ->(record, _column) { "#row-#{record.id}" })
      end

      def index_table
        render TableComponent.new(columns: columns, records:, selectable: true, bulk_actions: true,
          record_link: ->(record, _column) { "#row-#{record.id}" })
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
          {field: :status, label: "Status", field_type: :badge},
          {field: :created_on, label: "Created", field_type: :date}
        ]
        render TableComponent.new(columns: hash_columns, records:, empty_message: "No records found")
      end

      private

      def columns
        [
          CmAdmin::Models::Column.new("title", field_type: :string, header: "Title"),
          CmAdmin::Models::Column.new("status", field_type: :badge, header: "Status"),
          CmAdmin::Models::Column.new("created_on", field_type: :date, header: "Created")
        ]
      end

      def records
        [
          Row.new(id: 1, title: "Quarterly report", status: "live", created_on: "2026-10-01"),
          Row.new(id: 2, title: "Draft announcement", status: "draft", created_on: "2026-10-14"),
          Row.new(id: 3, title: "Archived memo", status: "archived", created_on: "2026-11-02")
        ]
      end
    end
  end
end
