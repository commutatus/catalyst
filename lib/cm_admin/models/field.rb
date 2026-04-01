require_relative 'utils/associations'
require_relative 'utils/helpers'
require_relative 'utils/field_type_validation'

module CmAdmin
  module Models
    class Field
      include Utils::Associations
      include Utils::Helpers
      include Utils::FieldTypeValidation

      attr_accessor :field_name, :label, :label_method, :header, :field_type, :format, :precision,
                    :width, :helper_method, :preview, :link_text, :prefix, :suffix, :tag_class, :height,
                    :display_if, :association_name, :association_type, :col_size, :header_html_attrs,
                    :display_as_local_time, :copyable

      def initialize(field_name, attributes = {})
        @field_name = field_name
        set_default_values
        attributes.each do |key, value|
          send("#{key}=", value)
        end
        self.height = 50 if field_type == :image && height.nil?
        self.width = 50 if field_type == :image && width.nil?
        self.display_if = ->(_arg) { true } if display_if.nil?
        self.display_as_local_time = true if display_as_local_time.nil?
        self.copyable = default_copyable_value if copyable.nil?

        validation_for_association
        validate_field_type
      end

      def set_default_values
        self.precision = 2
        self.tag_class = {}
        self.header_html_attrs = {}
        self.col_size = nil
        self.field_type = :string
        self.label = default_field_name_transformations(field_name.to_s.titleize)
      end

      private

      def default_copyable_value
        case field_type.to_s
        when 'string', 'text', 'integer', 'decimal', 'link', 'link_to_phone', 'link_to_email'
          true
        else
          false
        end
      end
    end
  end
end
