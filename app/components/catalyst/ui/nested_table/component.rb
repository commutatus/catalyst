module Catalyst
  module UI
    # Read-only table of associated records inside a show-page section
    # (`nested_form_field ... display_type: :table`).
    #
    # fields:         Catalyst::Models::Field objects, one per column
    # records:        a collection, a single record (has_one) or nil
    # name:           association name, emitted as data-table-name
    # label:          heading above the table; nil renders none
    # serial_numbers: prepend a "Sl No." column
    module NestedTable
      class Component < Catalyst::ApplicationComponent
        def initialize(fields:, records:, name: nil, label: nil, serial_numbers: false)
          @fields = fields || []
          @records = records
          @name = name
          @label = label
          @serial_numbers = serial_numbers
        end

        def label?
          @label.present?
        end

        def heading
          @label.to_s.titleize
        end

        def serial_numbers?
          @serial_numbers
        end

        def records
          case @records
          when ActiveRecord::Relation, Array then @records
          else [@records].compact_blank
          end
        end

        # Show fields put the same attributes on the th and the td, and never truncate.
        def columns
          @columns ||= @fields.map do |field|
            html_attrs = (field.header_html_attrs || {}).merge("data-field-type" => field.field_type.to_s)
            Catalyst::TableColumn.wrap(field, label: field.label, no_wrap: true, html_attrs:)
          end
        end
      end
    end
  end
end
