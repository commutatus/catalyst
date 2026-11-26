module Catalyst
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
        when Catalyst::Models::Section
          entity.section_fields.flat_map { |field| field_names_for(field[:object]) } +
            entity.rows.flat_map { |row| field_names_for(row) }
        when Catalyst::Models::Row
          (entity.sections + entity.row_fields).flat_map { |item| field_names_for(item) }
        else
          entity.respond_to?(:field_name) ? [entity.field_name.to_sym] : []
        end
      end
    end
  end
end
