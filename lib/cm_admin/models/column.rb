require_relative 'utils/associations'
require_relative 'utils/field_type_validation'

module CmAdmin
  module Models
    class Column
      include Utils::Associations
      include Utils::FieldTypeValidation

      attr_accessor :field_name, :field_type, :header, :format, :prefix, :suffix, :exportable, :round, :height, :width,
                    :cm_css_class, :link, :url, :custom_method, :helper_method, :managable, :lockable, :drawer_partial, :tag_class,
                    :display_if, :association_name, :association_type, :viewable, :link_text, :export_method, :add_to_filter,
                    :card_image, :card_footer, :no_wrap, :display_as_local_time, :field_identifier, :copyable

      def initialize(field_name, attributes = {})
        @field_name = field_name
        set_default_values
        attributes.each do |key, value|
          send("#{key}=", value)
        end

        # formatting header (either field_name or value present in header attribute)
        send("header=", format_header)
        if field_type == :image
          self.height = if height.nil? && card_image
                          185
                        elsif height.nil? && !card_image
                          50
                        end
          self.width = if width.nil? && card_image
                         222
                       elsif width.nil? && !card_image
                         50
                       end
        end
        self.display_if = ->(_arg) { true } if display_if.nil?
        self.export_method = self.field_name if export_method.nil?
        self.display_as_local_time = true if display_as_local_time.nil?
        self.field_identifier = set_field_identifier
        self.copyable = default_copyable_value if copyable.nil?

        validate_kanban_columns
        validation_for_association
        validate_field_type
      end

      # returns a string value as a header (either field_name or value present in header attribute)
      def format_header
        if header.present?
          header.to_s
        elsif field_type.to_s == 'association'
          association_name.to_s.titleize
        else
          field_name.to_s.titleize
        end
      end

      def set_default_values
        self.exportable = true
        self.managable = true
        self.lockable = false
        self.viewable = true
        self.tag_class = {}
        self.field_type = :string
        self.card_image = false
        self.card_footer = false
        self.add_to_filter = true
        self.no_wrap = false
      end

      def validate_kanban_columns
        raise 'Only one column can be card image or card footer in a card view.' if card_image && card_footer
        raise 'Only card image can only be field type image.' if card_image && field_type != :image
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

      class << self
        def find_by(model, action_name, search_hash)
          model.available_fields[action_name].find { |column| column.field_name == search_hash[:name] }
        end
      end

      private

      def set_field_identifier
        return field_identifier if field_identifier.present?

        if field_type == :association
          :"#{association_name}_#{field_name}"
        else
          field_name
        end
      end
    end
  end
end
