require_relative "utils/associations"
require_relative "utils/helpers"
require_relative "utils/field_type_validation"
require_relative "utils/copyable_helper"
require_relative "utils/column_type_mapper"
require_relative "utils/inline_edit"

module Catalyst
  module Models
    class Field
      include Utils::Associations
      include Utils::Helpers
      include Utils::FieldTypeValidation
      include Utils::CopyableHelper
      include Utils::ColumnTypeMapper
      include Utils::InlineEdit

      attr_accessor :field_name, :label, :label_method, :header, :field_type, :format, :precision,
        :width, :helper_method, :preview, :link_text, :prefix, :suffix, :badge_class, :height,
        :display_if, :association_name, :association_type, :col_size, :header_html_attrs,
        :display_as_local_time, :copyable, :copy_format, :timezone, :badge_helper_texts, :inline_edit, :mcp

      def initialize(field_name, attributes = {})
        @field_name = field_name
        ar_model = attributes.delete(:ar_model)
        set_default_values
        field_type_provided = attributes.key?(:field_type)
        attributes.each do |key, value|
          send(:"#{key}=", value) unless value.nil?
        end
        # Infer field_type from column type if not explicitly provided
        if !field_type_provided && ar_model.present?
          inferred_type = infer_field_type_from_model(ar_model, field_name)
          self.field_type = inferred_type if inferred_type.present?
        end

        self.height = 50 if field_type == :image && height.nil?
        self.width = 50 if field_type == :image && width.nil?
        self.display_if = ->(_arg) { true } if display_if.nil?
        self.display_as_local_time = true if display_as_local_time.nil?
        self.copyable = copyable_by_default?(field_type) if copyable.nil?

        validation_for_association
        validate_field_type
        validate_badge_classes
        normalize_inline_edit
      end

      def set_default_values
        self.precision = 2
        self.mcp = true
        self.badge_class = {}
        self.badge_helper_texts = {}
        self.header_html_attrs = {}
        self.col_size = nil
        self.field_type = :string
        self.label = default_field_name_transformations(field_name.to_s.titleize)
      end
    end
  end
end
