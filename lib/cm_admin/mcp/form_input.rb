module CmAdmin
  module Mcp
    class FormInput
      SKIPPED_INPUT_TYPES = %i[hidden single_file_upload multi_file_upload].freeze
      OPTION_SCOPED_INPUT_TYPES = %i[single_select multi_select custom_single_select checkbox_group radio_button
        radio_button_group].freeze

      Entry = Struct.new(:field, :conditions) do
        def name = field.field_name.to_s

        def input? = SKIPPED_INPUT_TYPES.exclude?(field.input_type.to_sym)

        def hidden? = field.input_type.to_sym == :hidden
      end

      NestedEntry = Struct.new(:nested_field, :conditions, :reflection, :form) do
        def key = "#{nested_field.field_name}_attributes"

        def collection? = reflection.collection?
      end

      attr_reader :ar_model, :entries, :nested_entries

      def self.for_new_action(cm_model)
        entities = Array(cm_model.available_fields[:new])
        new_action = ::CmAdmin::Models::Action.find_by(cm_model, name: "new")
        entities += new_action.steps.flat_map(&:entities) if new_action&.progressive?
        new(cm_model.ar_model, entities)
      end

      def initialize(ar_model, entities)
        @ar_model = ar_model
        @entries = []
        @nested_entries = []
        Array(entities).each { |entity| collect(entity, []) }
        @entries.uniq!(&:name)
        @nested_entries.uniq!(&:key)
      end

      def any_input?
        entries.any? { |entry| entry.input? || entry.hidden? } || nested_entries.any?
      end

      def schema
        inputs = entries.select(&:input?)
        properties = inputs.to_h { |entry| [entry.name, ToolSchema.form_field_schema(entry.field, ar_model)] }
        nested_entries.each { |nested| properties[nested.key] = nested_schema(nested) }
        {type: "object", properties:, required: inputs.select { |entry| entry.field.required_for?(ar_model) }.map(&:name)}
      end

      def attributes_for(args, record: ar_model.new, params: nil)
        args = args.to_h.deep_stringify_keys
        params ||= ActionController::Parameters.new(ar_model.model_name.param_key => args)
        begin
          record.assign_attributes(args.slice(*entries.select(&:input?).map(&:name)))
        rescue ArgumentError => e
          record.errors.add(:base, e.message)
          raise ActiveRecord::RecordInvalid, record
        end
        hidden = hidden_values(record)
        record.assign_attributes(hidden)
        defaults = default_values(record, args)
        record.assign_attributes(defaults)

        attributes = entries.each_with_object({}) do |entry, acc|
          next unless visible?(entry.conditions, record, params) && !disabled?(entry.field, record)

          if entry.hidden?
            acc[entry.name] = hidden[entry.name] if hidden.key?(entry.name)
          elsif entry.input? && args.key?(entry.name)
            acc[entry.name] = args[entry.name]
          elsif defaults.key?(entry.name)
            acc[entry.name] = defaults[entry.name]
          end
        end
        validate_option_values!(record, attributes, params)

        nested_entries.each do |nested|
          rows = nested_rows(nested, args[nested.key])
          next if rows.empty? || !visible?(nested.conditions, record, params)
          next if nested.collection? && !nested.nested_field.is_creatable.call(record)

          built = rows.map do |row|
            nested.form.attributes_for(row, record: record.association(nested.reflection.name).build, params:)
          end
          attributes[nested.key] = nested.collection? ? built : built.first
        end
        attributes
      end

      private

      def collect(entity, conditions)
        case entity
        when ::CmAdmin::Models::FormField
          @entries << Entry.new(entity, conditions + [entity.display_if])
        when ::CmAdmin::Models::NestedField
          collect_nested(entity, conditions)
        when ::CmAdmin::Models::Section
          return if entity.partial || entity.dynamic_fields

          section_conditions = conditions + [entity.display_if]
          entity.rows.each { |row| collect(row, section_conditions) }
          entity.section_fields.each { |item| collect(item[:object], section_conditions) }
        when ::CmAdmin::Models::Row
          (entity.row_fields + entity.sections).each { |item| collect(item, conditions) }
        when ::CmAdmin::Models::Step
          entity.entities.each { |item| collect(item, conditions) }
        end
      end

      def collect_nested(nested_field, conditions)
        reflection = ar_model.reflect_on_association(nested_field.field_name)
        return if reflection.nil? || reflection.polymorphic?
        return unless ar_model.method_defined?(:"#{nested_field.field_name}_attributes=")

        form = self.class.new(reflection.klass, nested_field.fields + nested_field.associated_fields)
        return unless form.any_input?

        @nested_entries << NestedEntry.new(nested_field, conditions + [nested_field.display_if], reflection, form)
      end

      def nested_schema(nested)
        item = nested.form.schema
        label = nested.nested_field.label.presence || nested.nested_field.field_name.to_s.titleize
        return item.merge(description: label) unless nested.collection?

        {type: "array", items: item, description: "#{label}. Each item creates one record"}
      end

      def nested_rows(nested, value)
        return [] if value.blank?
        return [value] unless nested.collection?

        value.is_a?(Hash) ? value.values : Array(value)
      end

      def hidden_values(record)
        entries.each_with_object({}) do |entry, acc|
          next unless entry.hidden?

          value = resolve_hidden_value(entry, record)
          acc[entry.name] = value unless value.nil?
        end
      end

      def resolve_hidden_value(entry, record)
        default = entry.field.default_value
        return resolve_default(default, record, entry.field) unless default.nil?

        record.send(entry.field.field_name) if record.respond_to?(entry.field.field_name)
      end

      def validate_option_values!(record, attributes, params)
        entries.each do |entry|
          field = entry.field
          next unless OPTION_SCOPED_INPUT_TYPES.include?(field.input_type.to_sym)
          next unless attributes.key?(entry.name)
          next if field.options_url.present?

          allowed = allowed_option_values(field, record, params)
          next if allowed.nil?

          submitted = Array(attributes[entry.name]).reject { |value| value.nil? || value == "" }.map(&:to_s)
          invalid = submitted - allowed
          next if invalid.empty?

          record.errors.add(field.field_name, "has invalid option value(s): #{invalid.join(", ")}")
        end
        raise ActiveRecord::RecordInvalid, record if record.errors.any?
      end

      def allowed_option_values(field, record, params)
        options = if field.helper_method.present?
          invoke_helper(field.helper_method, record, field.field_name, params)
        elsif field.collection.is_a?(Array)
          field.collection
        elsif record.class.defined_enums[field.field_name.to_s].present?
          record.class.public_send(field.field_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
        end
        return if options.nil?

        Array(options).map { |option| option_value(option).to_s }
      rescue => e
        Rails.logger.error "[mcp] option lookup for #{ar_model}##{field.field_name} failed: #{e.class}: #{e.message}"
        nil
      end

      def option_value(option)
        if option.is_a?(Array)
          option.last
        elsif option.is_a?(Hash)
          option[:value] || option["value"]
        else
          option
        end
      end

      def helper_default(symbol, record, field)
        invoke_helper(symbol, record, field.field_name)
      rescue => e
        Rails.logger.error "[mcp] field #{field.field_name} default :#{symbol} failed: #{e.class}: #{e.message}"
        nil
      end

      def invoke_helper(symbol, record, field_name, params = ActionController::Parameters.new)
        helper = Object.new.extend(::CmAdmin::CustomHelper)
        helper.define_singleton_method(:params) { params }
        helper.send(symbol, record, field_name)
      end

      def default_values(record, args)
        entries.each_with_object({}) do |entry, acc|
          next if entry.hidden?

          default = entry.field.default_value
          next if args.key?(entry.name) || default.nil?

          value = resolve_default(default, record, entry.field)
          acc[entry.name] = value unless value.nil?
        end
      end

      def resolve_default(default, record, field)
        return helper_default(default, record, field) if default.is_a?(Symbol)
        return default.call(record) if default.respond_to?(:call)

        default
      end

      def visible?(conditions, record, params)
        conditions.all? do |condition|
          (condition.parameters.length >= 2) ? condition.call(record, params) : condition.call(record)
        end
      end

      def disabled?(field, record)
        field.disabled.respond_to?(:call) ? field.disabled.call(record) : field.disabled
      end
    end
  end
end
