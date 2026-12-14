module Catalyst
  module UI
    module NestedTable
      # The read-only table a show-page section renders for a nested field.
      class ComponentPreview < ViewComponent::Preview
        Row = Struct.new(:id, :title, :quantity, :status)

        # @param serial_numbers toggle
        # @param labelled toggle
        def playground(serial_numbers: true, labelled: true)
          render Component.new(fields:, records:, name: :line_items, serial_numbers:,
            label: ("line items" if labelled))
        end

        # A has_one association passes a single record.
        def single_record
          render Component.new(fields:, records: records.first, name: :line_item)
        end

        def no_records
          render Component.new(fields:, records: [], name: :line_items, label: "line items")
        end

        private

        def fields
          [
            Catalyst::Models::Field.new(:title, label: "Item"),
            Catalyst::Models::Field.new(:quantity, field_type: :integer),
            Catalyst::Models::Field.new(:status, field_type: :badge,
              badge_class: {packed: "cm-badge-yellow", shipped: "cm-badge-green"})
          ]
        end

        def records
          [Row.new(1, "Widget", 2, "packed"), Row.new(2, "Gadget", 5, "shipped")]
        end
      end
    end
  end
end
