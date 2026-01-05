require_relative 'utils/associations'
require_relative 'utils/helpers'
require_relative 'utils/field_type_validation'
require_relative 'utils/field_type_inference'

module CmAdmin
  module Models
    class Field
      include Utils::Associations
      include Utils::Helpers
      include Utils::FieldTypeValidation

      attr_accessor :field_name, :label, :label_method, :header, :field_type, :format, :precision,
                    :width, :helper_method, :preview, :link_text, :prefix, :suffix, :tag_class, :height,
                    :display_if, :association_name, :association_type, :col_size, :header_html_attrs,
                    :ar_model

      def initialize(field_name, attributes = {})
        @field_name = field_name
        @ar_model = attributes.delete(:ar_model)
        set_default_values
        attributes.each do |key, value|
          send("#{key}=", value)
        end
        self.height = 50 if field_type == :image && height.nil?
        self.width = 50 if field_type == :image && width.nil?
        self.display_if = ->(_arg) { true } if display_if.nil?

        validation_for_association
        validate_field_type
      end

      def set_default_values
        self.precision = 2
        self.tag_class = {}
        self.header_html_attrs = {}
        self.col_size = nil
        self.field_type = infer_field_type_from_database || :string
        self.label = default_field_name_transformations(field_name.to_s.titleize)
      end

      def infer_field_type_from_database
        return nil unless @ar_model && @field_name
        
        Utils::FieldTypeInference.infer_field_type(@ar_model, @field_name)
      end
    end
  end
end
