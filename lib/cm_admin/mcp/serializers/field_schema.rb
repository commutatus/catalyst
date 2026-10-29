module CmAdmin
  module Mcp
    module Serializers
      module FieldSchema
        MONEY_FIELD_TYPES = %w[money money_with_symbol].freeze
        DATE_FIELD_TYPES = %w[date datetime].freeze

        module_function

        def index_properties(cm_model)
          field_properties(cm_model, :index)
        end

        def show_properties(cm_model)
          field_properties(cm_model, :show)
        end

        def field_properties(cm_model, action_name)
          model = cm_model.ar_model || cm_model.name.constantize
          fields = action_fields(cm_model, action_name)
          return column_properties(model) if fields.blank?

          properties = fields.each_with_object({}) do |field, acc|
            key = field_key(field)
            next if key.blank?

            acc[key.to_s] = field_schema(field, model)
          end

          properties["id"] = map_column_type_to_json_schema(model.columns_hash["id"]&.type) unless properties.key?("id")

          # Show emits friendly_id for friendly and formatted_id records, so it is declared for every show
          if action_name == :show
            properties["friendly_id"] = {"type" => %w[string null], "description" => "Friendly ID if available"}
          end

          properties.with_indifferent_access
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

        def field_schema(field, model)
          return {type: %w[string null]} unless model

          owner = field_owner(field, model)
          if owner && (field.field_name.is_a?(String) || field.field_name.is_a?(Symbol))
            return money_schema if money_field?(owner, field)

            column = owner.columns_hash[field.field_name.to_s]
            enum_values = owner.defined_enums[field.field_name.to_s]
            return map_column_type_to_json_schema(column.type, enum_values:, array: column.array) if column
          end

          # Without a column the value comes from a method or store accessor that may return a Date or a timestamp
          # string, so date and datetime fields are declared as plain strings, which accept either
          return {type: %w[string null]} if DATE_FIELD_TYPES.include?(field.field_type.to_s)

          map_column_type_to_json_schema(field.field_type)
        end

        # Association fields read their value from the associated record, so their type comes from that model.
        # An unresolvable association falls back to the field type rather than dropping the whole tool.
        def field_owner(field, model)
          return model unless field.field_type.to_s == "association"

          reflection = model.reflect_on_association(field.association_name) if field.association_name.present?
          reflection.klass if reflection && !reflection.polymorphic?
        rescue NameError
          nil
        end

        # Checked before the column lookup because money-rails attributes have no column of the same name
        def money_field?(owner, field)
          owner.try(:monetized_attributes)&.key?(field.field_name.to_s) || MONEY_FIELD_TYPES.include?(field.field_type.to_s)
        end

        # Matches Money#to_hash (money-rails), which serializes as {cents:, currency_iso:}
        def money_schema
          {type: %w[object null], properties: {cents: {type: "integer"}, currency_iso: {type: "string"}}}
        end

        def column_properties(model)
          properties = {}
          enums = model.respond_to?(:defined_enums) ? model.defined_enums : {}

          model.column_names.each do |column|
            column_type = model.columns_hash[column]&.type
            properties[column] = map_column_type_to_json_schema(column_type, enum_values: enums[column],
              array: model.columns_hash[column]&.array)
          end

          properties["friendly_id"] = {"type" => %w[string null], "description" => "Friendly ID if available"} if model.respond_to?(:friendly)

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

        def association_field_with_array_name?(field)
          return false unless field.respond_to?(:field_type) && field.respond_to?(:field_name) &&
            field.respond_to?(:association_name)

          field.field_type.to_s == "association" && field.field_name.is_a?(Array) && field.association_name.present?
        end
      end
    end
  end
end
