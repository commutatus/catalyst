module CmAdmin
  module Models
    class Step
      attr_reader :name, :entities

      def initialize(name, current_action:, cm_model:)
        raise ArgumentError, "Step name cannot be blank" if name.blank?

        @name = name
        @entities = []
        @current_action = current_action
        @cm_model = cm_model
      end

      def field_names
        @entities.flat_map { |entity| field_names_for(entity) }
      end

      def field_for_error?(attribute)
        attr = attribute.to_s
        root_attr = attr.split(".").first
        candidates = [attr, root_attr, "#{attr}_id", "#{attr.singularize}_ids", "#{root_attr.singularize}_ids"].map(&:to_sym)
        field_names.intersect?(candidates)
      end

      private

      def field_names_for(entity)
        case entity
        when CmAdmin::Models::Section
          entity.section_fields.filter_map do |field|
            object = field[:object]
            next if object.is_a?(CmAdmin::Models::Field)

            object.field_name.to_sym if object.respond_to?(:field_name)
          end
        when CmAdmin::Models::Row
          entity.row_fields.filter_map do |field|
            field.field_name.to_sym unless field.is_a?(CmAdmin::Models::Field)
          end + entity.sections.flat_map { |section| field_names_for(section) }
        else
          []
        end
      end
    end
  end
end
