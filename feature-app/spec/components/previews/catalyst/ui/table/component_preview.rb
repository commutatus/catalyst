module Catalyst
  module UI
    module Table
      # The bare table shell. Pages render it through RecordsTable (index, associated
      # index, dashboards), NestedTable (show page) or NestedFormTable (nested forms).
      class ComponentPreview < ViewComponent::Preview
        ROWS = [["Quarterly report", "draft"], ["Team announcement", "live"]].freeze

        # @display page index
        # @param variant select { choices: [index, nested, form] }
        # @param empty toggle
        def playground(variant: :index, empty: false)
          render Component.new(columns:, variant: variant.to_sym, empty:, empty_message: "No records found") do
            body_rows
          end
        end

        # Leading and trailing header slots hold columns that are not data, such as
        # serial numbers or row actions.
        #
        # @display page index
        def with_header_slots
          render Component.new(columns:) do |table|
            table.with_leading_header { tag.th("#") }
            table.with_trailing_header { tag.th("Actions") }
            body_rows(leading: true, trailing: true)
          end
        end

        private

        def columns
          [Catalyst::TableColumn.new(name: :title, label: "Title"), Catalyst::TableColumn.new(name: :status, label: "Status", field_type: :badge)]
        end

        def body_rows(leading: false, trailing: false)
          helpers = ApplicationController.helpers
          helpers.safe_join(ROWS.each_with_index.map do |cells, index|
            tds = cells.map { |cell| helpers.tag.td(cell) }
            tds.unshift(helpers.tag.td(index + 1)) if leading
            tds.push(helpers.tag.td("…")) if trailing
            helpers.tag.tr(helpers.safe_join(tds))
          end)
        end
      end
    end
  end
end
