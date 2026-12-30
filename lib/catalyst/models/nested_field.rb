require_relative "../dsl_constants"

module Catalyst
  module Models
    class NestedField
      # NestedField is like a container to hold Field and FormField object

      attr_accessor :field_name, :display_type, :fields, :associated_fields, :parent_field,
        :header, :label, :submit_text, :is_deletable, :is_creatable, :is_positionable,
        :show_serial_numbers, :is_clonable, :display_if, :allowed_grid_fields,
        :grid_column_count, :default_view_type, :enable_floating_label, :html_attrs, :mcp

      def initialize(field_name, attributes = {})
        @field_name = field_name
        set_default_values
        attributes.each do |key, value|
          send(:"#{key}=", value)
        end
        validate_arguments
      end

      def set_default_values
        self.display_type = :table
        self.fields = []
        self.associated_fields = []
        self.submit_text = "+ Add #{@field_name.to_s.titleize}"
        self.is_deletable = ->(_) { true }
        self.is_creatable = ->(_) { true }
        self.is_positionable = ->(_) { false }
        self.is_clonable = ->(_) { false }
        self.show_serial_numbers = ->(_) { false }
        self.display_if = ->(_) { true }
        self.allowed_grid_fields = []
        self.grid_column_count = 6
        self.default_view_type = :table
        self.enable_floating_label = true
        self.html_attrs = {}
        self.mcp = true
      end

      private

      def validate_arguments
        if (1..12).exclude?(grid_column_count)
          raise ArgumentError,
            "Invalid grid_column_count value #{grid_column_count} for #{field_name}"
        end
        return unless DslConstants::NESTED_VIEW_TYPES.exclude?(default_view_type)

        raise ArgumentError,
          "Invalid view_type value #{default_view_type} for #{field_name}"
      end
    end
  end
end
