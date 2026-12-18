module Catalyst
  # Permits only the params a form lets the user fill in: the fields it declares, minus those hidden by display_if or
  # disabled, plus the model's additional_permitted_fields.
  class FormParams
    ARRAY_INPUT_TYPES = %i[multi_select checkbox_group multi_file_upload].freeze
    NESTED_ROW_KEYS = %w[id _destroy].freeze
    MULTIPARAMETER_SUFFIX = /\(\w+\)\z/

    # raw: the submitted attributes. record: a throwaway copy of the record as the form was opened with it, which this
    # class changes to find out which fields the submitted values reveal. params: passed to display_if lambdas.
    def initialize(raw:, record:, definition:, params:, additional: [], associated_record: nil, name: nil)
      @raw = raw
      @record = record
      @definition = definition
      @params = params
      @additional = Array.wrap(additional)
      @associated_record = associated_record
      @name = name
    end

    def permit
      permitted = permit_visible_fields
      permitted.merge!(permit_additional)
      nested_entries.group_by(&:key).each do |key, entries|
        next unless @raw.key?(key)

        rows = permit_nested(key, entries)
        permitted[key] = rows if rows
      end
      log_ignored(permitted)
      permitted
    end

    private

    # A field can be shown because of the value submitted for another one, as when the form is rendered again after a
    # failed save. So the values allowed so far are applied to the record until they reveal no more fields. A field
    # that a later value hides again is dropped at the end.
    def permit_visible_fields
      filters = {}
      @disabled = {}
      loop do
        @visible_definitions = visible_definitions
        revealed = visible_filters.except(*filters.keys)
        break if revealed.empty?

        filters.merge!(revealed)
        probe(permit_raw(revealed))
      end
      permit_raw(filters.slice(*visible_filters(check_disabled: false).keys))
    end

    # A failing dynamic_fields lambda leaves its fields out instead of failing the save.
    def visible_definitions
      dynamic = @definition.dynamic_sections.filter_map do |section|
        next unless visible?(section.conditions)

        @definition.resolve_dynamic_section(section, @record, @associated_record)
      rescue => e
        Rails.logger.error "[catalyst] dynamic_fields for #{@record.class} failed: #{e.class}: #{e.message}"
        nil
      end
      [@definition, *dynamic]
    end

    def visible_filters(check_disabled: true)
      entries = @visible_definitions.flat_map(&:entries).select do |entry|
        visible?(entry.conditions) && !(check_disabled && disabled?(entry))
      end
      entries.each_with_object({}) do |entry, filters|
        param_names(entry.name).each { |name| filters[name] = array?(entry, name) ? {name => []} : name }
      end
    end

    # Decided on the record as it was before the submitted value could change it, so a submission can't enable a field
    # by also sending the value its disabled lambda reads. A field first revealed later is judged on the record that
    # revealed it.
    def disabled?(entry)
      key = [entry.name, entry.field.object_id]
      return @disabled[key] if @disabled.key?(key)

      @disabled[key] = FormDefinition.disabled?(entry.field, @record)
    end

    def nested_entries
      @visible_definitions.flat_map(&:nested_entries).select { |entry| visible?(entry.conditions) }
    end

    def visible?(conditions) = FormDefinition.visible?(conditions, @record, @params)

    # money-rails fields can be declared as price or price_cents.
    def param_names(name)
      base = name.delete_suffix("_cents")
      names = @record.has_attribute?("#{base}_cents") ? [base, "#{base}_cents"] : [name]
      names.select { |attribute| @record.respond_to?(:"#{attribute}=") }
    end

    def array?(entry, name)
      ARRAY_INPUT_TYPES.include?(entry.input_type) || entry.field.html_attrs&.dig(:multiple) ||
        @record.class.columns_hash[name]&.sql_type.to_s.end_with?("[]")
    end

    # Only known keys are passed to permit, so apps that set action_on_unpermitted_parameters to :raise don't fail on
    # fields that are permitted separately.
    def permit_raw(filters)
      keys = @raw.keys.select { |key| filters.key?(key.sub(MULTIPARAMETER_SUFFIX, "")) }
      @raw.slice(*keys).permit(*filters.values)
    end

    # Assigning association ids to a saved record writes to the database at once, and uploads aren't needed to
    # evaluate display_if, so neither is applied.
    def probe(values)
      @record.assign_attributes(values.reject { |name, _value| skip_probe?(name) })
    end

    def skip_probe?(name)
      (name.end_with?("_ids") && !@record.has_attribute?(name)) || @record.class.reflect_on_attachment(name).present?
    end

    def permit_additional
      nested_keys = nested_entries.map(&:key)
      filters = @additional.flat_map do |filter|
        filter.is_a?(Hash) ? filter.to_h.stringify_keys.except(*nested_keys).map { |key, value| {key => value} } : filter
      end
      keys = filters.map { |filter| filter.is_a?(Hash) ? filter.keys.first : filter.to_s }
      @raw.slice(*@raw.keys.select { |key| keys.include?(key.sub(MULTIPARAMETER_SUFFIX, "")) }).permit(*filters)
    end

    def additional_for(key)
      @additional.grep(Hash).flat_map { |filter| Array.wrap(filter.stringify_keys[key]) }
    end

    # Opt-ins for nested attributes apply at any depth, so they are passed down to the rows too.
    def nested_additional
      @additional.grep(Hash).map { |filter| filter.select { |key, _value| key.to_s.end_with?("_attributes") } }
    end

    def permit_nested(key, entries)
      value = @raw[key]
      return permit_row(key, entries, value) if !entries.first.collection? || single_row?(value)
      return value.grep(ActionController::Parameters).map { |row| permit_row(key, entries, row) } if value.is_a?(Array)
      return unless value.is_a?(ActionController::Parameters)

      rows = value.keys.select { |row_key| value[row_key].is_a?(ActionController::Parameters) }
      ActionController::Parameters.new(rows.index_with { |row_key| permit_row(key, entries, value[row_key]) }).permit!
    end

    def single_row?(value) = value.is_a?(ActionController::Parameters) && value.key?("id")

    def permit_row(key, entries, row)
      return unless row.is_a?(ActionController::Parameters)

      reflection = entries.first.reflection
      child = nested_record(reflection, row)
      definition = FormDefinition.new(reflection.klass, entries.flat_map(&:entities), include_partials: true)
      self.class.new(raw: row, record: child, definition:, params: @params, name: "#{@name}.#{key}",
        additional: additional_for(key) + nested_additional + row_keys(entries, child)).permit
    end

    def row_keys(entries, child)
      positionable = child.respond_to?(:position) && entries.any? { |entry| entry.nested_field.is_positionable.call(child) }
      positionable ? [*NESTED_ROW_KEYS, "position"] : NESTED_ROW_KEYS
    end

    def nested_record(reflection, row)
      association = @record.association(reflection.name)
      existing = Array.wrap(association.load_target)
      existing = existing.select { |child| child.id.to_s == row["id"].to_s } if reflection.collection?
      return existing.first if existing.first
      return association.build if reflection.collection?

      # Building a has_one on a saved record deletes the current child.
      reflection.klass.new.tap { |child| association.set_inverse_instance(child) }
    end

    # Names only, as ignored values can be sensitive.
    def log_ignored(permitted)
      ignored = @raw.keys - permitted.keys
      return if ignored.empty?

      Rails.logger.warn "[catalyst] Ignored params the #{@name} form doesn't let the user fill in: " \
        "#{ignored.map(&:inspect).join(", ").truncate(500)}. Declare them with form_field, or list them in additional_permitted_fields."
    end
  end
end
