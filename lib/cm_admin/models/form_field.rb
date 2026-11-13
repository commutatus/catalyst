require_relative "utils/helpers"
require_relative "utils/column_type_mapper"

module CmAdmin
  module Models
    class FormField
      include Utils::Helpers
      include Utils::ColumnTypeMapper

      attr_accessor :field_name, :label, :header, :input_type, :collection, :disabled, :helper_method,
        :placeholder, :display_if, :html_attrs, :target, :col_size, :options_url, :helper_text,
        :image_preview, :can_create_new_entity, :header_html_attrs, :is_required, :default_value,
        :timezone, :label_link
      attr_reader :fetch_config

      VALID_INPUT_TYPES = %i[
        integer decimal string single_select multi_select date date_time text phone switch custom_single_select
        checkbox_group single_file_upload multi_file_upload hidden rich_text check_box radio_button custom_string
        custom_date radio_button_group color_picker email
      ].freeze

      def initialize(field_name, input_type, attributes = {})
        @field_name = field_name
        ar_model = attributes.delete(:ar_model)
        input_type_provided = input_type.present?
        set_default_values
        self.input_type = input_type if input_type_provided
        attributes.each do |key, value|
          send(:"#{key}=", value) unless value.nil?
        end

        # Infer input_type from column type if not explicitly provided
        if !input_type_provided && ar_model.present?
          inferred_type = infer_input_type_from_model(ar_model, field_name)
          self.input_type = inferred_type if inferred_type.present?
        end

        set_default_placeholder
        self.display_if = ->(_arg) { true } if display_if.nil?
        return if VALID_INPUT_TYPES.include?(self.input_type.to_sym)

        raise ArgumentError,
          "Kindly select a valid input type like #{VALID_INPUT_TYPES.sort.to_sentence(last_word_connector: ", or ")} instead of #{self.input_type} for form field #{field_name}"
      end

      def set_default_values
        self.disabled = ->(_arg) { false } if display_if.nil?
        self.label = default_field_name_transformations(field_name.to_s.titleize)
        self.input_type = :string
        self.html_attrs = {}
        self.header_html_attrs = {}
        self.target = {}
        self.col_size = nil
        self.image_preview = false
        self.can_create_new_entity = false
        self.is_required = false
        self.label_link = nil
      end

      def fetch_config=(config)
        @fetch_config = {
          model: config.fetch(:model).to_s,
          scope_name: config.fetch(:scope_name).to_s,
          dependent_fields: Array(config[:dependent_fields]).map(&:to_s),
          title: (config[:title].presence || :cm_display_name).to_s,
          value: (config[:value].presence || :id).to_s
        }
      end

      def required_for?(ar_model)
        required_association = ar_model.reflect_on_all_associations(:belongs_to).any? do |association|
          !association.options[:optional] && "#{association.name}_id" == field_name.to_s
        end
        is_required || required_association || ar_model._validators[field_name.to_sym].map(&:kind).include?(:presence)
      end

      def set_default_placeholder
        return unless placeholder.nil?

        default_placeholder = case input_type&.to_sym
        when :single_select, :multi_select, :date, :date_time
          "Select #{humanized_field_value(field_name)}"
        else
          "Enter #{humanized_field_value(field_name)}"
        end

        self.placeholder = default_field_name_transformations(default_placeholder)
      end
    end
  end
end
