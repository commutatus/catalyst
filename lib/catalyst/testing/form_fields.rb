module Catalyst
  module Testing
    # Lists the form fields a catalyst block declares for an action, walking rows, sections and nested fields.
    module FormFields
      Entry = Struct.new(:name, :field, :nested_in) do
        def nested? = nested_in.present?
      end

      module_function

      def for(ct_model, action_name)
        action = ct_model.find_action(action_name)
        entities = Array(ct_model.available_fields[action_name.to_s]) + Array(action&.steps).flat_map(&:entities)
        entities.flat_map { |entity| entries(entity, nil) }
      end

      def names(ct_model, action_name) = self.for(ct_model, action_name).reject(&:nested?).map { |entry| entry.name.to_s }

      # A dynamic form or section declares its fields while it renders, so they cannot be listed up front.
      def dynamic?(ct_model, action_name)
        return true if ct_model.find_action(action_name)&.dynamic_form?

        Array(ct_model.available_fields[action_name.to_s]).any? { |entity| dynamic_entity?(entity) }
      end

      def dynamic_entity?(entity)
        case entity
        when Catalyst::Models::Row
          entity.sections.any? { |section| dynamic_entity?(section) }
        when Catalyst::Models::Section
          entity.dynamic? || Array(entity.rows).any? { |row| dynamic_entity?(row) }
        else
          false
        end
      end

      # The fields a show page or a tab declares with `field`.
      def shown_names(ct_model, action_name)
        Array(ct_model.available_fields[action_name.to_s]).flat_map { |entity| entries(entity, nil, Catalyst::Models::Field) }
          .map { |entry| entry.name.to_s }
      end

      def entries(entity, nested_in, field_class = Catalyst::Models::FormField)
        case entity
        when Catalyst::Models::Row
          (entity.sections + entity.row_fields).flat_map { |child| entries(child, nested_in, field_class) }
        when Catalyst::Models::Section
          children = entity.section_fields.map { |child| child[:object] } + Array(entity.rows)
          children.flat_map { |child| entries(child, nested_in, field_class) }
        when Catalyst::Models::NestedField
          [Entry.new(entity.field_name, entity, nested_in)] +
            (entity.fields + entity.associated_fields).flat_map { |child| entries(child, entity.field_name, field_class) }
        when field_class
          [Entry.new(entity.field_name, entity, nested_in)]
        else
          []
        end
      end
    end
  end
end
