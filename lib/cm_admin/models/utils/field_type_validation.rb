module CmAdmin
  module Models
    module Utils
      module FieldTypeValidation
        extend ActiveSupport::Concern

        VALID_FIELD_TYPES = %i[association
                               attachment
                               boolean
                               color_picker
                               custom
                               date
                               datetime
                               decimal
                               drawer
                               enum
                               image
                               integer
                               link
                               link_to_phone
                               link_to_email
                               money
                               money_with_symbol
                               rich_text
                               string
                               tag
                               text].freeze

        VALID_TAG_COLORS = %w[blue yellow orange purple cyan green gray red].freeze

        VALID_TAG_CLASSES = VALID_TAG_COLORS.map { |color| "cm-badge-#{color}" }.freeze

        def validate_field_type
          return if VALID_FIELD_TYPES.include?(field_type&.to_sym)

          raise ArgumentError,
                "Kindly select a valid field type like #{VALID_FIELD_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{field_type} for field #{field_name}"
        end

        def validate_tag_classes
          return if tag_class.blank?

          values = tag_class.values
          return if values.all? { |value| VALID_TAG_CLASSES.include?(value.to_s) }

          raise ArgumentError,
                "tag_class must contain only valid tag classes like #{VALID_TAG_CLASSES.sort.to_sentence(last_word_connector: ', or ')}, error in #{tag_class} for field #{field_name}"
        end
      end
    end
  end
end
