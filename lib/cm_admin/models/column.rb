require_relative 'utils/associations'
require_relative 'utils/field_type_validation'
require_relative 'utils/copyable_helper'
require_relative 'utils/column_type_mapper'

module CmAdmin
  module Models
    class Column
      include Utils::Associations
      include Utils::FieldTypeValidation
      include Utils::CopyableHelper
      include Utils::ColumnTypeMapper

      attr_accessor :field_name, :field_type, :header, :format, :prefix, :suffix, :exportable, :round, :height, :width,
                    :cm_css_class, :link, :url, :custom_method, :helper_method, :managable, :lockable, :drawer_partial, :badge_class,
                    :display_if, :association_name, :association_type, :viewable, :link_text, :export_method, :add_to_filter,
                    :card_image, :card_footer, :no_wrap, :display_as_local_time, :field_identifier, :copyable, :copy_format,
                    :timezone, :precision, :badge_helper_texts, :hidden_by_default

      def initialize(field_name, attributes = {})
        @field_name = field_name
        ar_model = attributes.delete(:ar_model)
        set_default_values
        field_type_provided = attributes.key?(:field_type)
        attributes.each do |key, value|
          send("#{key}=", value) unless value.nil?
        end

        # Infer field_type from column type if not explicitly provided
        if !field_type_provided && ar_model.present?
          inferred_type = infer_field_type_from_model(ar_model, field_name)
          self.field_type = inferred_type if inferred_type.present?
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
        self.copyable = copyable_by_default?(field_type) if copyable.nil?

        validate_kanban_columns
        validate_column_constraints
        validation_for_association
        validate_field_type
        validate_badge_classes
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
        self.badge_class = {}
        self.badge_helper_texts = {}
        self.field_type = :string
        self.card_image = false
        self.card_footer = false
        self.add_to_filter = true
        self.no_wrap = false
        self.precision = 2
        self.hidden_by_default = false
      end

      def validate_kanban_columns
        raise 'Only one column can be card image or card footer in a card view.' if card_image && card_footer
        raise 'Only card image can only be field type image.' if card_image && field_type != :image
      end

      def validate_column_constraints
        raise "'hidden_by_default' cannot be combined with 'lockable' for #{field_name}." if hidden_by_default && lockable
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
