module Catalyst
  module Mcp
    class FormInput
      SKIPPED_INPUT_TYPES = %i[hidden].freeze
      FILE_INPUT_TYPES = %i[single_file_upload multi_file_upload].freeze
      AUDIT_FOREIGN_KEYS = %w[created_by_id updated_by_id].freeze
      OPTION_SCOPED_INPUT_TYPES = %i[single_select multi_select custom_single_select checkbox_group radio_button
        radio_button_group].freeze

      Entry = Struct.new(:field, :conditions) do
        def name = field.field_name.to_s

        def input? = SKIPPED_INPUT_TYPES.exclude?(field.input_type.to_sym)

        def hidden? = field.input_type.to_sym == :hidden

        def file? = FILE_INPUT_TYPES.include?(field.input_type.to_sym)
      end

      NestedEntry = Struct.new(:nested_field, :conditions, :reflection, :form) do
        def key = "#{nested_field.field_name}_attributes"

        def collection? = reflection.collection?
      end

      DynamicSection = Struct.new(:section, :conditions)

      PolymorphicParent = Struct.new(:reflection, :model_names) do
        def id_key = reflection.foreign_key.to_s

        def type_key = reflection.foreign_type.to_s

        def keys = [id_key, type_key]
      end

      BRACKET_FIELD_NAME = /\A([^\[\]]+)((?:\[[^\[\]]*\])+)\z/

      attr_reader :ar_model, :entries, :nested_entries, :foreign_keys, :polymorphic_parents, :loose_attributes

      class << self
        def for_new_action(ct_model)
          for_record_form(ct_model, :new)
        end

        def for_edit_action(ct_model)
          for_record_form(ct_model, :edit, editing: true)
        end

        def for_action_fields(ct_model, action_name)
          entities = Array(ct_model.available_fields[action_name.to_sym])
          new(ct_model.ar_model, entities, editing: false, expose_foreign_keys: false,
            loose_attributes: loose_attributes_for(ct_model))
        end

        private

        def for_record_form(ct_model, action_name, editing: false)
          entities = Array(ct_model.available_fields[action_name])
          action = ::Catalyst::Models::Action.find_by(ct_model, name: action_name.to_s)
          entities += action.steps.flat_map(&:entities) if action&.progressive?
          new(ct_model.ar_model, entities, editing:, loose_attributes: loose_attributes_for(ct_model))
        end
      end

      def self.loose_attributes_for(ct_model)
        Array(ct_model.additional_permitted_fields).each_with_object({}) do |permitted, acc|
          if permitted.is_a?(Hash)
            permitted.each { |key, value| acc[key.to_s] = value.is_a?(Array) ? :array : :object }
          else
            acc[permitted.to_s] = :any
          end
        end
      end

      def initialize(ar_model, entities, editing: false, expose_foreign_keys: true, loose_attributes: {})
        @ar_model = ar_model
        @editing = editing
        @expose_foreign_keys = expose_foreign_keys
        @loose_attributes = loose_attributes
        @entries = []
        @nested_entries = []
        @dynamic_sections = []
        Array(entities).each { |entity| collect(entity, []) }
        @entries.uniq!(&:name)
        @nested_entries.uniq!(&:key)
        @foreign_keys = foreign_key_reflections
        @polymorphic_parents = polymorphic_parent_reflections
      end

      def editing? = @editing

      def params_for(args)
        with_uploads(args.to_h.deep_stringify_keys)
      end

      def assignable_names = entries.select(&:input?).map(&:name) + foreign_keys.keys + polymorphic_parents.flat_map(&:keys)

      def any_input?
        entries.any? { |entry| entry.input? || entry.hidden? } || nested_entries.any? || loose_attributes.any?
      end

      def schema
        inputs = entries.select(&:input?)
        properties = inputs.to_h { |entry| [entry.name, ToolSchema.form_field_schema(entry.field, ar_model)] }
        loose_attributes.each { |name, kind| properties[name] ||= loose_schema(name, kind) }
        nested_entries.each { |nested| properties[nested.key] = nested_schema(nested) }
        foreign_keys.each { |fk, reflection| properties[fk] = foreign_key_schema(reflection) }
        polymorphic_parents.each { |parent| properties.merge!(polymorphic_parent_schema(parent)) }
        {type: "object", properties:, required: inputs.select { |entry| entry.field.required_for?(ar_model) }.map(&:name)}
      end

      def attributes_for(args, record: ar_model.new, params: nil)
        args = args.to_h.deep_stringify_keys
        params ||= ActionController::Parameters.new(ar_model.model_name.param_key => args)
        begin
          args = with_uploads(args)
          record.assign_attributes(args.slice(*assignable_names))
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

        attributes.merge!(args.slice(*foreign_keys.keys, *polymorphic_parents.flat_map(&:keys)))
        attributes.merge!(dynamic_attributes(record, args, params))

        nested_entries.each do |nested|
          rows = nested_rows(nested, args[nested.key])
          next if rows.empty? || !visible?(nested.conditions, record, params)
          next if !editing? && nested.collection? && !nested.nested_field.is_creatable.call(record)

          built = rows.filter_map { |row| nested_row_attributes(nested, record, row, params) }
          next if built.empty?

          attributes[nested.key] = nested.collection? ? built : built.first
        end
        attributes
      end

      private

      def with_uploads(args)
        files = entries.select(&:file?)
        uploads = files.filter_map do |entry|
          value = args[entry.name]
          next if value.nil?

          attachable = if entry.field.input_type.to_sym == :multi_file_upload
            Array.wrap(value).map { |file| Upload.attachable(file) }
          else
            Upload.attachable(value)
          end
          [entry.name, attachable]
        end
        args.except(*files.map(&:name)).merge(uploads.to_h)
      end

      def foreign_key_reflections
        return {} if editing? || !@expose_foreign_keys

        ar_model.reflect_on_all_associations(:belongs_to).each_with_object({}) do |reflection, acc|
          fk = reflection.foreign_key.to_s
          next if reflection.polymorphic? || AUDIT_FOREIGN_KEYS.include?(fk) || entries.any? { |entry| entry.name == fk }
          next if nested_entries.any? { |nested| nested.reflection.name == reflection.name }
          next unless ar_model.attribute_names.include?(fk) && ::Catalyst::Model.find_by(name: reflection.klass.name)

          acc[fk] = reflection
        end
      end

      # A polymorphic belongs_to names its parent class in a string column, so the
      # choice is limited to Catalyst models that declare the inverse association
      # (has_many/has_one ... as: :name); CreateTool resolves and authorizes the
      # parent against that list before saving.
      def polymorphic_parent_reflections
        return [] if editing? || !@expose_foreign_keys

        ar_model.reflect_on_all_associations(:belongs_to).filter_map do |reflection|
          next unless reflection.polymorphic?

          parent = PolymorphicParent.new(reflection, polymorphic_model_names(reflection))
          next if parent.model_names.empty?
          next if (parent.keys & entries.map(&:name)).any?
          next unless (parent.keys - ar_model.attribute_names).empty?

          parent
        end
      end

      def polymorphic_model_names(reflection)
        ::Catalyst.config.catalyst_models.filter_map do |ct_model|
          parent_class = ct_model.ar_model
          inverse = parent_class.reflect_on_all_associations.any? do |association|
            association.options[:as]&.to_sym == reflection.name && association.klass <= ar_model
          rescue NameError
            false
          end
          ct_model.name if inverse
        end.uniq.sort
      end

      def polymorphic_parent_schema(parent)
        tools = parent.model_names.map { |name| "#{Catalyst::Model.mcp_name_for(name)}_list" }.join(", ")
        {
          parent.type_key => {
            "type" => %w[string null],
            "enum" => parent.model_names + [nil],
            "description" => "Model of the parent record #{parent.reflection.name} belongs to. Send it with #{parent.id_key}."
          },
          parent.id_key => {
            "type" => %w[string integer null],
            "description" => "ID of the parent record, of the model given in #{parent.type_key}. Find IDs with #{tools}.",
            "x-model-names" => parent.model_names
          }
        }
      end

      def foreign_key_schema(reflection)
        klass_name = reflection.klass.name
        {
          "type" => %w[string integer null],
          "description" => "ID of the associated #{klass_name} record. " \
            "Find IDs with #{Catalyst::Model.mcp_name_for(klass_name)}_list or #{Catalyst::Model.mcp_name_for(klass_name)}_get.",
          "x-model-name" => klass_name
        }
      end

      def collect(entity, conditions)
        case entity
        when ::Catalyst::Models::FormField
          @entries << Entry.new(entity, conditions + [entity.display_if])
        when ::Catalyst::Models::NestedField
          collect_nested(entity, conditions)
        when ::Catalyst::Models::Section
          return if entity.partial

          section_conditions = conditions + [entity.display_if]
          if entity.dynamic_fields
            @dynamic_sections << DynamicSection.new(entity, section_conditions)
            return
          end
          entity.rows.each { |row| collect(row, section_conditions) }
          entity.section_fields.each { |item| collect(item[:object], section_conditions) }
        when ::Catalyst::Models::Row
          (entity.row_fields + entity.sections).each { |item| collect(item, conditions) }
        when ::Catalyst::Models::Step
          entity.entities.each { |item| collect(item, conditions) }
        end
      end

      def collect_nested(nested_field, conditions)
        reflection = ar_model.reflect_on_association(nested_field.field_name)
        return if reflection.nil? || reflection.polymorphic?
        return unless ar_model.method_defined?(:"#{nested_field.field_name}_attributes=")

        form = self.class.new(reflection.klass, nested_field.fields + nested_field.associated_fields,
          editing: @editing, expose_foreign_keys: false)
        return unless form.any_input?

        @nested_entries << NestedEntry.new(nested_field, conditions + [nested_field.display_if], reflection, form)
      end

      def nested_schema(nested)
        item = nested.form.schema
        if editing?
          item[:properties] = {
            id: {type: %w[string integer], description: "ID of the existing record to update or destroy; omit to create a new one"},
            _destroy: {type: "boolean", description: "Set true to remove this record"}
          }.merge(item[:properties])
          item[:required] = []
        end
        label = nested.nested_field.label.presence || nested.nested_field.field_name.to_s.titleize
        return item.merge(description: label) unless nested.collection?

        description = "#{label}. #{editing? ? "Items with an id update that record, items without create one, and _destroy removes it" : "Each item creates one record"}"
        {type: "array", items: item, description:}
      end

      def nested_rows(nested, value)
        return [] if value.blank?
        return [value] unless nested.collection?

        value.is_a?(Hash) ? value.values : Array(value)
      end

      # For edits, a row with an `id` targets an existing child and `_destroy` marks it
      # for removal (mirroring accepts_nested_attributes_for); rows without an `id`
      # create new children, so they stay gated by is_creatable.
      def nested_row_attributes(nested, record, row, params)
        association = record.association(nested.reflection.name)
        existing = editing? ? existing_nested_child(nested, association, row) : nil

        if editing? && destroy_row?(row)
          return if row["id"].blank? || (existing.present? && !nested.nested_field.is_deletable.call(existing))

          return {"id" => row["id"], "_destroy" => "1"}
        end

        if existing.nil?
          return if nested.collection? && !nested.nested_field.is_creatable.call(record)

          existing = association.build
        end

        attributes = nested.form.attributes_for(row, record: existing, params:)
        attributes["id"] = row["id"] if editing? && row["id"].present?
        attributes
      end

      def existing_nested_child(nested, association, row)
        if nested.collection?
          return if row["id"].blank?

          association.load_target.detect { |child| child.id.to_s == row["id"].to_s }
        else
          association.load_target
        end
      end

      def destroy_row?(row)
        ActiveModel::Type::Boolean.new.cast(row["_destroy"])
      end

      def loose_schema(name, kind)
        description = "Additional attribute permitted by the form. Dynamic form fields " \
          "(e.g. \"#{name}[field-key]\") are sent as values keyed by their inner name; " \
          "file-typed values accept the same upload object as file fields."
        case kind
        when :object then {type: "object", additionalProperties: true, description:}
        when :array then {type: "array", description:}
        else {description:}
        end
      end

      # Dynamic-field sections build their FormFields per record at render time (e.g.
      # "data[slug]"), so their inner names cannot appear in the static schema. Values
      # arrive nested inside the additional_permitted_fields attributes the section
      # writes into; the section is evaluated against the record here so visibility,
      # option validation and file uploads behave like the rendered form.
      def dynamic_attributes(record, args, params)
        return {} if @dynamic_sections.empty? && loose_attributes.empty?

        grouped = resolved_dynamic_entries(record, params).group_by { |entry| bracket_path(entry.name)&.first }
        result = {}

        loose_attributes.each_key do |name|
          value = args[name]
          next if value.nil?

          result[name] = (value.is_a?(Hash) && grouped[name].present?) ?
            apply_dynamic_entries(grouped[name], value, record, params) : value
        end

        grouped.fetch(nil, []).each do |entry|
          next unless entry.input? && args.key?(entry.name) &&
            visible?(entry.conditions, record, params) && !disabled?(entry.field, record)

          result[entry.name] = dynamic_value(entry, args[entry.name], record)
        end

        raise ActiveRecord::RecordInvalid, record if record.errors.any?

        result
      end

      def resolved_dynamic_entries(record, params)
        @dynamic_sections.flat_map do |dynamic|
          next [] unless visible?(dynamic.conditions, record, params)

          section = dynamic.section.dup
          section.section_fields = []
          begin
            section.instance_exec(record, associated_record_for(params), &section.dynamic_fields)
          rescue => e
            Rails.logger.error "[mcp] dynamic_fields for #{ar_model} failed: #{e.class}: #{e.message}"
            next []
          end
          section.section_fields.filter_map do |item|
            field = item[:object]
            Entry.new(field, [field.display_if]) if field.is_a?(::Catalyst::Models::FormField)
          end
        end
      end

      def associated_record_for(params)
        param_key = ar_model.model_name.param_key
        klass = params["associated_class"] || params.dig(param_key, "associated_class")
        id = params["associated_id"] || params.dig(param_key, "associated_id")
        return unless klass.is_a?(String) && id.is_a?(String)

        ::Catalyst::Model.find_by(name: klass.classify)&.ar_model&.find_by(id: id)
      end

      def apply_dynamic_entries(dynamic_entries, obj, record, params)
        result = obj.deep_dup
        dynamic_entries.each do |entry|
          path = bracket_path(entry.name)&.drop(1)
          next if path.blank?

          container, key = deep_locate(result, path)
          next unless container

          if visible?(entry.conditions, record, params) && !disabled?(entry.field, record)
            raw = dynamic_value(entry, container[key], record)
            container[key] = raw
            validate_entry_option!(entry, raw, record, params)
          else
            container.delete(key)
          end
        end
        result
      end

      # A blob cannot be nested inside a serialised attribute like `data`, so it is
      # replaced by its signed_id - the same value the admin UI submits after a
      # direct upload.
      def dynamic_value(entry, raw, record)
        return raw if !entry.file? || !raw.is_a?(Hash) ||
          !(raw.key?("signed_id") || raw.key?("url") || raw.key?("base64"))

        attachable = Upload.attachable(raw)
        attachable.is_a?(ActiveStorage::Blob) ? attachable.signed_id : attachable
      rescue ArgumentError => e
        record.errors.add(:base, e.message)
        raw
      end

      def bracket_path(name)
        match = BRACKET_FIELD_NAME.match(name.to_s)
        return unless match

        [match[1], *match[2].scan(/\[([^\[\]]*)\]/).flatten]
      end

      def deep_locate(hash, keys)
        keys[0...-1].each do |key|
          break unless hash.is_a?(Hash)

          hash = hash[key]
        end
        [hash, keys.last] if hash.is_a?(Hash) && hash.key?(keys.last)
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
        return resolve_default(default, record, entry.field) if !editing? && !default.nil?

        record.send(entry.field.field_name) if record.respond_to?(entry.field.field_name)
      end

      def validate_option_values!(record, attributes, params)
        entries.each do |entry|
          next unless attributes.key?(entry.name)
          next if entry.field.fetch_config(record).present?

          validate_entry_option!(entry, attributes[entry.name], record, params)
        end
        raise ActiveRecord::RecordInvalid, record if record.errors.any?
      end

      def validate_entry_option!(entry, value, record, params)
        field = entry.field
        return unless OPTION_SCOPED_INPUT_TYPES.include?(field.input_type.to_sym)
        return if field.fetch_config(record).present?

        allowed = allowed_option_values(field, record, params)
        return if allowed.nil?

        submitted = Array(value).reject { |item| item.nil? || item == "" }.map(&:to_s)
        invalid = submitted - allowed
        return if invalid.empty?

        record.errors.add(field.field_name, "has invalid option value(s): #{invalid.join(", ")}")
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
        helper = Object.new.extend(::Catalyst::CustomHelper)
        helper.define_singleton_method(:params) { params }
        helper.send(symbol, record, field_name)
      end

      def default_values(record, args)
        return {} if editing?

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
          # Symbol-derived procs (e.g. display_if: lambda(&:active?)) report two parameters
          # but forward extra args to the method, so they must be called with the record only.
          takes_params = condition.parameters.length >= 2 && condition.parameters.none? { |type, _| type == :rest }
          takes_params ? condition.call(record, params) : condition.call(record)
        end
      end

      def disabled?(field, record)
        field.disabled.respond_to?(:call) ? field.disabled.call(record) : field.disabled
      end
    end
  end
end
