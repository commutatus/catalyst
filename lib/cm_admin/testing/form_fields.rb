module CmAdmin
  module Testing
    # Lists the form fields a cm_admin block declares for an action, walking rows, sections and nested fields.
    module FormFields
      Entry = Struct.new(:name, :field, :nested_in) do
        def nested? = nested_in.present?
      end

      module_function

      def for(cm_model, action_name)
        action = cm_model.find_action(action_name)
        entities = Array(cm_model.available_fields[action_name.to_s]) + Array(action&.steps).flat_map(&:entities)
        entities.flat_map { |entity| entries(entity, nil) }
      end

      def names(cm_model, action_name) = self.for(cm_model, action_name).reject(&:nested?).map { |entry| entry.name.to_s }

      def entries(entity, nested_in)
        case entity
        when CmAdmin::Models::Row
          (entity.sections + entity.row_fields).flat_map { |child| entries(child, nested_in) }
        when CmAdmin::Models::Section
          children = entity.section_fields.map { |child| child[:object] } + Array(entity.rows)
          children.flat_map { |child| entries(child, nested_in) }
        when CmAdmin::Models::NestedField
          [Entry.new(entity.field_name, entity, nested_in)] +
            (entity.fields + entity.associated_fields).flat_map { |child| entries(child, entity.field_name) }
        when CmAdmin::Models::FormField
          [Entry.new(entity.field_name, entity, nested_in)]
        else
          []
        end
      end
    end
  end
end
