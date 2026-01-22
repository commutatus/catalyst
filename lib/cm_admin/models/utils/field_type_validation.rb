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

        def validate_field_type
          return if VALID_FIELD_TYPES.include?(field_type&.to_sym)

          raise ArgumentError,
                "Kindly select a valid field type like #{VALID_FIELD_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{field_type} for field #{field_name}"
        end

        def set_default_field_type
          return unless @ar_model

          ar_model_field = @ar_model.columns.find { |column| column.name == @field_name.to_s }
          return unless ar_model_field

          self.field_type = case ar_model_field.type
                            when :boolean, :integer, :datetime, :date, :string, :decimal, :text
                              ar_model_field.type
                            when :time, :timestamp
                              :datetime
                            when :bigint, :smallint
                              :integer
                            when :float
                              :decimal
                            else
                              :string
                            end
        end
      end
    end
  end
end
