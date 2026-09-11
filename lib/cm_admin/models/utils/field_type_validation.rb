module CmAdmin
  module Models
    module Utils
      module FieldTypeValidation
        extend ActiveSupport::Concern

        VALID_FIELD_TYPES = %i[association
                               attachment
                               badge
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
                               text].freeze

        VALID_BADGE_COLORS = %w[blue yellow orange purple cyan green gray red].freeze

        VALID_BADGE_CLASSES = VALID_BADGE_COLORS.map { |color| "cm-badge-#{color}" }.freeze

        def validate_field_type
          return if VALID_FIELD_TYPES.include?(field_type&.to_sym)

          raise ArgumentError,
                "Kindly select a valid field type like #{VALID_FIELD_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{field_type} for field #{field_name}"
        end

        def validate_badge_classes
          return if badge_class.blank?

          values = badge_class.values
          return if values.all? { |value| VALID_BADGE_CLASSES.include?(value.to_s) }

          raise ArgumentError,
                "badge_class must contain only valid badge classes like #{VALID_BADGE_CLASSES.sort.to_sentence(last_word_connector: ', or ')}, error in #{badge_class} for field #{field_name}"
        end
      end
    end
  end
end
