require_relative "utils/helpers"
require_relative "utils/assign_options"
require_relative "utils/column_type_mapper"
require_relative "fetch_config"

module Catalyst
  module Models
    class FormField
      include Utils::Helpers
      include Utils::ColumnTypeMapper
      include Utils::AssignOptions

      attr_accessor :field_name, :label, :header, :input_type, :collection, :disabled, :helper_method,
        :placeholder, :display_if, :html_attrs, :col_size, :helper_text,
        :image_preview, :can_create_new_entity, :header_html_attrs, :is_required, :default_value,
        :timezone, :label_link, :table_columns, :value_method, :multiple
      attr_writer :fetch_config

      VALID_INPUT_TYPES = %i[
        integer decimal string single_select multi_select date datetime text phone switch custom_single_select
        checkbox_group single_file_upload multi_file_upload hidden rich_text check_box radio_button custom_string
        custom_date radio_button_group color_picker email table_select
      ].freeze

      def initialize(field_name, input_type, attributes = {}, &block)
        @field_name = field_name
        ar_model = attributes.delete(:ar_model)
        input_type_provided = input_type.present?
        set_default_values
        self.input_type = input_type if input_type_provided
        assign_options(attributes)

        # Infer input_type from column type if not explicitly provided
        if !input_type_provided && ar_model.present?
          inferred_type = infer_input_type_from_model(ar_model, field_name)
          self.input_type = inferred_type if inferred_type.present?
        end

        instance_exec(&block) if block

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
        self.col_size = nil
        self.image_preview = false
        self.can_create_new_entity = false
        self.is_required = false
        self.label_link = nil
        self.table_columns = []
        self.value_method = nil
      end

      def table_select?
        input_type.to_sym == :table_select
      end

      # Whether a table_select picks many rows (checkboxes) or one (radio buttons):
      # the `multiple` option when given, otherwise what the attribute can hold.
      def multiple_for?(ar_model)
        return multiple unless multiple.nil?
        return false unless ar_model.respond_to?(:columns_hash)

        column = ar_model.columns_hash[field_name.to_s]
        return column.array.present? if column

        ar_model.reflect_on_all_associations.any? do |reflection|
          reflection.collection? && "#{reflection.name.to_s.singularize}_ids" == field_name.to_s
        end
      end

      # Options as [label, value] pairs. A table_select's collection or helper_method
      # returns records, so they are read with value_method and labelled by the first
      # column; every other input already returns pairs. MCP relies on this shape.
      def option_pairs(options, record = nil)
        return options unless table_select?

        if (config = fetch_config(record))
          return config.option_pairs(Array(options)).map { |label, value| [label.to_s, value] }
        end

        label = columns_for(options, record).first&.then { |column| Catalyst::TableColumn.wrap(column).name }
        method = resolved_value_method(options, record)
        Array(options).map { |option| [(label ? option.public_send(label) : option).to_s, option.public_send(method)] }
      end

      # The attribute submitted for each selected row. An explicit value_method wins,
      # then a fetch_config's, then the primary key for an association (`_id`/`_ids`),
      # so the first column can stay a label; any other field submits its first column.
      def resolved_value_method(options = [], record = nil)
        return value_method if value_method.present?
        return fetch_config(record).value_method.to_sym if fetch_config(record)
        return :id if field_name.to_s.end_with?("_id", "_ids")

        first = columns_for(options, record).first
        first ? Catalyst::TableColumn.wrap(first).name.to_sym : :id
      end

      # Columns of a table_select: the ones from its block, otherwise the index
      # columns of the fetch_config's or the records' own catalyst model.
      def columns_for(records, record = nil)
        return table_columns if table_columns.present?

        model_name = fetch_config(record)&.model ||
          (records.respond_to?(:first) ? records.first : records)&.class&.name
        ct_model = model_name && Catalyst::Model.find_by(name: model_name)
        Array(ct_model&.available_fields&.dig(:index))
      end

      def fetch_config(record = nil)
        FetchConfig.resolve(@fetch_config, record)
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
        when :single_select, :multi_select, :date, :datetime
          "Select #{humanized_field_value(field_name)}"
        else
          "Enter #{humanized_field_value(field_name)}"
        end

        self.placeholder = default_field_name_transformations(default_placeholder)
      end

      private

      # Used by the table_select block: `column :name, header: "Tag"` adds one column.
      def column(field_name, options = {})
        self.table_columns = (table_columns || []) + [Catalyst::Models::Column.new(field_name, options)]
      end
    end
  end
end
