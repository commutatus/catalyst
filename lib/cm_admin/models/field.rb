require_relative 'utils/associations'
require_relative 'utils/helpers'
require_relative 'utils/field_type_validation'
require_relative 'utils/copyable_helper'

module CmAdmin
  module Models
    class Field
      include Utils::Associations
      include Utils::Helpers
      include Utils::FieldTypeValidation
      include Utils::CopyableHelper

      attr_accessor :field_name, :label, :label_method, :header, :field_type, :format, :precision,
                    :width, :helper_method, :preview, :link_text, :prefix, :suffix, :tag_class, :height,
                    :display_if, :association_name, :association_type, :col_size, :header_html_attrs,
                    :display_as_local_time, :copyable, :copy_format, :ar_model

      def initialize(field_name:, attributes: {}, ar_model: nil)
        @field_name = field_name
        @ar_model = ar_model
        set_default_values
        set_default_field_type
        attributes.each do |key, value|
          send("#{key}=", value)
        end
        self.height = 50 if field_type == :image && height.nil?
        self.width = 50 if field_type == :image && width.nil?
        self.display_if = ->(_arg) { true } if display_if.nil?
        self.display_as_local_time = true if display_as_local_time.nil?
        self.copyable = copyable_by_default?(field_type) if copyable.nil?

        validation_for_association
        validate_field_type
        validate_tag_classes
      end

      def set_default_values
        self.precision = 2
        self.tag_class = {}
        self.header_html_attrs = {}
        self.col_size = nil
        self.field_type = :string
        self.label = default_field_name_transformations(field_name.to_s.titleize)
      end
    end
  end
end
