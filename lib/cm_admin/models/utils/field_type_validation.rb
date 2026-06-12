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

        def set_default_field_type
          return unless @ar_model

          ar_model_field = @ar_model.columns.find { |column| column.name == @field_name.to_s }
          return unless ar_model_field

          default_type = case ar_model_field.type
                         when :boolean
                           :boolean
                         when :integer, :bigint, :smallint
                           :integer
                         when :decimal, :float
                           :decimal
                         when :datetime, :time, :timestamp
                           :datetime
                         when :date
                           :date
                         when :text
                           :text
                         else
                           :string
                         end
          if respond_to?(:input_type=)
            self.input_type = case default_type
                              when :datetime
                                :date_time
                              when :boolean
                                :switch
                              else
                                default_type
                              end
          else
            self.field_type = default_type
          end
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
