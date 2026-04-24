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
                               secret
                               string
                               tag
                               text].freeze

        def validate_field_type
          return if VALID_FIELD_TYPES.include?(field_type&.to_sym)

          raise ArgumentError,
                "Kindly select a valid field type like #{VALID_FIELD_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{field_type} for field #{field_name}"
        end
      end
    end
  end
end
