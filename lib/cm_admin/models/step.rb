module CmAdmin
  module Models
    class Step
      attr_reader :name, :entities

      def initialize(name, current_action:, cm_model:)
        raise ArgumentError, 'Step name cannot be blank' if name.blank?

        @name = name
        @entities = []
        @current_action = current_action
        @cm_model = cm_model
      end

      def field_names
        @entities.flat_map { |entity| field_names_for(entity) }
      end

      private

      def field_names_for(entity)
        case entity
        when CmAdmin::Models::Section
          entity.section_fields.map { |field| field[:object].field_name.to_sym }
        when CmAdmin::Models::Row
          entity.sections.flat_map { |section| field_names_for(section) }
        else
          []
        end
      end
    end
  end
end
