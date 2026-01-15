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
                    :cm_model

      def initialize(field_name, attributes = {}, cm_model)
        @field_name = field_name
        @cm_model = cm_model
        set_default_values
        set_default_field_type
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
        self.field_type = :string
        self.label = default_field_name_transformations(field_name.to_s.titleize)
      end

      def set_default_field_type
        return unless @cm_model

        ar_model = @cm_model.ar_model
        ar_model_field = ar_model.columns.find { |column| column.name == @field_name.to_s }
        return unless ar_model_field

        self.field_type = case ar_model_field.type
                          when :boolean, :integer, :datetime, :date, :string
                            ar_model_field.type
                          else
                            :string
                          end
      end
    end
  end
end
