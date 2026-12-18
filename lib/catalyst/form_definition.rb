module Catalyst
  # The fields a form declares with form_field and nested_form_field, with the display_if conditions of every section
  # around them. Both the admin forms and the MCP tools decide what a request can set from this list.
  class FormDefinition
    FILE_INPUT_TYPES = %i[single_file_upload multi_file_upload].freeze

    Entry = Struct.new(:field, :conditions) do
      def name = field.field_name.to_s

      def input_type = field.input_type.to_sym

      def hidden? = input_type == :hidden

      def input? = !hidden?

      def file? = FILE_INPUT_TYPES.include?(input_type)
    end

    NestedEntry = Struct.new(:nested_field, :conditions, :reflection) do
      def key = "#{nested_field.field_name}_attributes"

      def collection? = reflection.collection?

      def entities = nested_field.fields + nested_field.associated_fields
    end

    DynamicSection = Struct.new(:section, :conditions) do
      def entities_for(record, associated_record) = [section.evaluate(record, associated_record)]
    end

    DynamicForm = Struct.new(:ct_model, :action, :conditions) do
      def entities_for(record, associated_record) = action.form_entities(ct_model, record, associated_record)
    end

    attr_reader :ar_model, :entries, :nested_entries, :dynamic_sections

    class << self
      def entities_for(ct_model, action_name)
        action = ::Catalyst::Models::Action.find_by(ct_model, name: action_name.to_s)
        return [DynamicForm.new(ct_model, action, [])] if action&.dynamic_form?

        Array(ct_model.available_fields[action_name]) + Array(action&.steps).flat_map(&:entities)
      end

      def visible?(conditions, record, params)
        conditions.compact.all? do |condition|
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

    # A section's partial can hold any inputs, so the MCP tools leave those sections out. Admin forms keep the
    # fields declared in the section's block, as that is how a partial's inputs are declared.
    def initialize(ar_model, entities, include_partials: false)
      @ar_model = ar_model
      @include_partials = include_partials
      @entries = []
      @nested_entries = []
      @dynamic_sections = []
      Array(entities).each { |entity| collect(entity, []) }
    end

    # A failing dynamic section in a static form only loses its own fields, as dynamic_fields did. Inside a
    # dynamic form the error propagates: skipping it would save the record without the form's values.
    def resolved_definitions(record, associated_record, params, visible_only: true)
      definitions = []
      pending = [[self, false]]
      until pending.empty?
        definition, in_dynamic_form = pending.shift
        definitions << definition
        definition.dynamic_sections.each do |dynamic|
          strict = in_dynamic_form || dynamic.is_a?(DynamicForm)
          next if visible_only && !self.class.visible?(dynamic.conditions, record, params)

          pending << [definition.resolve_dynamic_section(dynamic, record, associated_record), strict]
        rescue => e
          raise if strict

          Rails.logger.error "[catalyst] dynamic fields for #{record.class} failed: #{e.class}: #{e.message}"
        end
      end
      definitions
    end

    def resolve_dynamic_section(dynamic, record, associated_record)
      self.class.new(ar_model, dynamic.entities_for(record, associated_record), include_partials: @include_partials)
    end

    private

    def collect(entity, conditions)
      case entity
      when ::Catalyst::Models::FormField
        @entries << Entry.new(entity, conditions + [entity.display_if])
      when ::Catalyst::Models::NestedField
        collect_nested(entity, conditions)
      when ::Catalyst::Models::Section
        collect_section(entity, conditions + [entity.display_if])
      when ::Catalyst::Models::Row
        (entity.row_fields + entity.sections).each { |item| collect(item, conditions) }
      when ::Catalyst::Models::Step
        entity.entities.each { |item| collect(item, conditions) }
      when DynamicForm
        @dynamic_sections << entity
      end
    end

    def collect_section(section, conditions)
      return if section.partial && !@include_partials

      if section.dynamic?
        @dynamic_sections << DynamicSection.new(section, conditions)
        return
      end
      section.rows.each { |row| collect(row, conditions) }
      section.section_fields.each { |item| collect(item[:object], conditions) }
    end

    def collect_nested(nested_field, conditions)
      reflection = ar_model.reflect_on_association(nested_field.field_name)
      return if reflection.nil? || reflection.polymorphic?
      return unless ar_model.method_defined?(:"#{nested_field.field_name}_attributes=")

      @nested_entries << NestedEntry.new(nested_field, conditions + [nested_field.display_if], reflection)
    end
  end
end
