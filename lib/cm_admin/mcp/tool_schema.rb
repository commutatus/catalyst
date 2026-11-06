module CmAdmin
  module Mcp
    class ToolSchema
      SELECT_INPUT_TYPES = %i[single_select multi_select].freeze

      class << self
        def index_properties(cm_model)
          field_properties(cm_model, :index)
        end

        def show_properties(cm_model)
          field_properties(cm_model, :show).merge("friendly_id" => {"type" => %w[string null], "description" => "Friendly ID if available"})
        end

        def filter_schema(cm_model)
          index_action = ::CmAdmin::Models::Action.find_by(cm_model, name: "index")
          return {properties: {}, required: []} unless index_action

          properties = index_action.filters.each_with_object({}) do |filter, acc|
            next if filter.filter_type == :search

            name = Array(filter.db_column_name).first.to_s
            acc[name] = build_filter_schema(filter, name, cm_model.name)
          end

          {properties: properties, required: []}.with_indifferent_access
        rescue => e
          Rails.logger.error "[mcp] filter schema error for #{cm_model.name}: #{e.message}"
          {properties: {}, required: []}.with_indifferent_access
        end

        def action_fields(cm_model, action_name)
          return cm_model.available_fields[action_name] if action_name == :index

          cm_model.available_fields[action_name].each_with_object([]) do |entity, acc|
            collect_fields(entity, acc)
          end
        end

        def field_key(field)
          return nil unless field.respond_to?(:field_name)

          return "#{field.association_name}_#{field.field_name}" if field.field_type == :association

          field.field_name.to_s
        end

        def sensitive_column?(name)
          name.to_s.match?(/password|secret|token|digest|salt/)
        end

        private

        def field_properties(cm_model, action_name)
          model = cm_model.ar_model || cm_model.name.constantize
          fields = action_fields(cm_model, action_name)
          return column_properties(model) if fields.blank?

          properties = Array(fields).each_with_object({}) do |field, acc|
            key = field_key(field)
            next if key.blank?

            acc[key.to_s] = field_schema(field, model)
          end

          properties["id"] = map_column_type_to_json_schema(model.columns_hash["id"]&.type) unless properties.key?("id")

          properties.with_indifferent_access
        end

        def field_schema(field, model)
          return {type: %w[string null]} unless model

          owner = field_owner(field, model)
          if owner && !field.field_name.is_a?(Array)
            return map_column_type_to_json_schema(:money) if owner.try(:monetized_attributes)&.key?(field.field_name.to_s)

            column = owner.columns_hash[field.field_name.to_s]
            enum_values = owner.defined_enums[field.field_name.to_s]
            return map_column_type_to_json_schema(column.type, enum_values:, array: column.array) if column
          end

          return {type: %w[string null]} if field.field_type.to_s.in?(%w[date datetime])

          map_column_type_to_json_schema(field.field_type)
        end

        def field_owner(field, model)
          return model unless field.field_type.to_s == "association"

          reflection = model.reflect_on_association(field.association_name)
          reflection.klass if reflection && !reflection.polymorphic?
        rescue NameError
          nil
        end

        def column_properties(model)
          properties = {}
          enums = model.respond_to?(:defined_enums) ? model.defined_enums : {}

          model.column_names.each do |column|
            next if sensitive_column?(column)

            column_type = model.columns_hash[column]&.type
            properties[column] = map_column_type_to_json_schema(column_type, enum_values: enums[column],
              array: model.columns_hash[column]&.array)
          end

          if model.respond_to?(:rich_text_association_names)
            model.rich_text_association_names.each do |association_name|
              field_name = association_name.to_s.sub(/^rich_text_/, "")
              properties[field_name] = {"type" => %w[string null], "description" => "Rich text content"}
            end
          end

          properties.with_indifferent_access
        end

        def map_column_type_to_json_schema(column_type, enum_values: nil, array: false)
          schema = case column_type
          when :integer, :bigint, :smallint then {type: "integer"}
          when :float, :decimal then {type: "number"}
          when :boolean then {type: "boolean"}
          when :date, :datetime, :timestamp, :time
            {type: "string", format: (column_type == :date) ? "date" : "date-time"}
          when :json, :jsonb then {type: "object"}
          when :money, :money_with_symbol then {type: "object", properties: {cents: {type: "integer"}, currency_iso: {type: "string"}}}
          else {type: "string"}
          end

          if enum_values.present?
            schema = {type: %w[string null], enum: enum_values.keys + [nil]}
          else
            schema[:type] = [schema[:type], "null"].flatten.uniq
          end
          return {type: %w[array null], items: schema} if array

          schema
        end

        def collect_fields(entity, fields)
          case entity
          when CmAdmin::Models::Field, CmAdmin::Models::Column
            fields << entity
          when CmAdmin::Models::Section
            return if entity.parent_section

            entity.section_fields.each { |item| collect_fields(item[:object], fields) }
            entity.rows.each { |row| collect_fields(row, fields) }
          when CmAdmin::Models::Row
            entity.row_fields.each { |field| collect_fields(field, fields) }
            entity.sections.each { |section| collect_fields(section, fields) }
          end
        end

        def build_filter_schema(filter, filter_name, model_name)
          schema = {
            :type => (filter.filter_type == :multi_select) ? "array" : "string",
            :description => filter.placeholder || filter.display_name || filter_name.humanize,
            "x-filter-type" => filter.filter_type.to_s
          }.with_indifferent_access
          schema[:items] = {type: "string"} if filter.filter_type == :multi_select
          return schema unless SELECT_INPUT_TYPES.include?(filter.filter_type)

          if filter.helper_method
            schema["x-helper-method"] = filter.helper_method.to_s
            schema["x-model-name"] = model_name
          elsif filter.collection.present?
            schema["x-collection"] = filter.collection.to_s
          end
          schema
        end
      end
    end
  end
end
