module Catalyst
  module Mcp
    class ToolSchema
      SELECT_INPUT_TYPES = %i[single_select multi_select].freeze
      MULTI_VALUE_FORM_INPUT_TYPES = %i[multi_select checkbox_group].freeze
      FORM_INPUT_COLUMN_TYPES = {
        integer: :integer, decimal: :decimal, switch: :boolean, check_box: :boolean, date: :date, datetime: :datetime
      }.freeze
      SEARCH_SCHEMA = {:type => "string", :description => "Text search", "x-filter-type" => "search"}.freeze
      RANGE_BOUNDS = {
        date: {type: "string", format: "date", pattern: "^\\d{4}-\\d{2}-\\d{2}$"},
        range: {type: "number"}
      }.freeze

      class << self
        def index_properties(ct_model)
          field_properties(ct_model, :index)
        end

        def show_properties(ct_model)
          field_properties(ct_model, :show).merge("friendly_id" => {"type" => %w[string null], "description" => "Friendly ID if available"})
        end

        def filters_property(ct_model, search: false)
          properties = filter_schema(ct_model, search:)
          return if properties.empty?

          {type: "object", description: "Filter parameters. Use fetch_options for select filters.", properties:}
        end

        def show_output_schema(ct_model)
          properties = show_properties(ct_model)
          properties["record_url"] = {type: %w[string null], description: "URL of the record in the admin UI"}
          properties["nested_fields"] = {type: "object", description: "Nested field data"}
          {type: "object", properties:}
        end

        def filter_schema(ct_model, search: false)
          filters = Filters.definitions(ct_model)
          schema = filters.each_with_object({}) do |filter, acc|
            next if filter.filter_type == :search

            name = Array(filter.db_column_name).first.to_s
            acc[name] = build_filter_schema(filter, name, ct_model.ar_model)
          end
          schema["search"] = SEARCH_SCHEMA if search && Filters.search_filter(filters)
          schema
        rescue => e
          Rails.logger.error "[mcp] filter schema error for #{ct_model.name}: #{e.message}"
          {}
        end

        # Tool schemas are built once for every user, so they list all fields; responses pass a block to keep only the
        # ones the current user may see.
        def action_fields(ct_model, action_name, &visible)
          hidden = hidden_fields(ct_model).map { |field| field_key(field) }
          fields = ct_model.available_fields[action_name]
          if action_name == :index
            fields = fields.select(&visible) if visible
          else
            fields = fields.each_with_object([]) { |entity, acc| collect_fields(entity, acc, &visible) }
          end
          fields.reject { |field| hidden.include?(field_key(field)) }
        end

        # Fields declared with mcp: false on the index or show page. Hiding a field on one page hides it on both.
        def hidden_fields(ct_model)
          fields = ct_model.available_fields.values_at(:index, :show).flat_map { |entities| flatten_entities(Array(entities)) }
          fields.select { |field| field.try(:mcp) == false && !field.is_a?(Catalyst::Models::NestedField) }
        end

        # The database columns behind hidden fields, which tools must not filter, sort or aggregate by.
        def hidden_columns(ct_model)
          monetized = ct_model.ar_model.try(:monetized_attributes).to_h
          hidden_fields(ct_model).reject { |field| field.field_type.to_s == "association" }
            .flat_map { |field| [field.field_name.to_s, monetized[field.field_name.to_s]] }.compact
        end

        def sort_columns(ct_model)
          ct_model.sort_columns.map { |sort| sort.column.to_s } - hidden_columns(ct_model)
        end

        def custom_export?(field)
          field.field_type.to_s == "custom" && field.respond_to?(:export_method) && field.export_method.to_s != field.field_name.to_s
        end

        def form_field_schema(field, ar_model)
          input_type = field.input_type.to_sym
          multi_value = MULTI_VALUE_FORM_INPUT_TYPES.include?(input_type)
          column = ar_model.columns_hash[field.field_name.to_s]
          schema = if FormInput::FILE_INPUT_TYPES.include?(input_type)
            upload_schema(input_type)
          elsif column
            map_column_type_to_json_schema(column.type, enum_values: ar_model.defined_enums[column.name], array: column.array || multi_value)
          elsif multi_value
            {type: "array", items: {type: %w[string integer]}}
          else
            map_column_type_to_json_schema(FORM_INPUT_COLUMN_TYPES.fetch(input_type, :string))
          end

          description = [(field.label if field.label.is_a?(String)), field.helper_text].compact_blank
          if field.helper_method.present?
            schema["x-helper-method"] = field.helper_method.to_s
            schema["x-model-name"] = ar_model.name
            description << "Call fetch_options with helper_method '#{field.helper_method}' to get valid values"
          elsif (enum_values = ar_model.defined_enums[field.field_name.to_s])
            if multi_value
              schema[:items] = (schema[:items] || {}).merge(enum: enum_values.keys)
            else
              schema["enum"] = enum_values.keys
            end
          end
          schema[:description] = description.join(". ") if description.any?
          schema.with_indifferent_access
        end

        def upload_schema(input_type)
          file = {
            type: "object",
            properties: {
              signed_id: {type: "string", description: "Preferred for files. Get it from file_upload_request after uploading the bytes to its upload_url. Attaching replaces existing file(s)"},
              base64: {type: "string", description: "File contents encoded as base64, with a data: URL prefix allowed. Provide with filename. Use only for small files, since the bytes go through the chat. Attaching replaces existing file(s)"},
              filename: {type: "string", description: "Required with base64. Optional for url"},
              content_type: {type: "string", description: "MIME type such as image/png. Detected from the file when omitted"},
              url: {type: "string", description: "Public http or https URL to download the file from, up to #{Upload.inline_limit_label}. Redirects are not followed"}
            }
          }
          (input_type == :multi_file_upload) ? {type: "array", items: file} : file
        end

        def field_key(field)
          return nil unless field.respond_to?(:field_name)

          return "#{field.association_name}_#{field.field_name}" if field.field_type == :association

          field.field_name.to_s
        end

        private

        def field_properties(ct_model, action_name)
          model = ct_model.ar_model || ct_model.name.constantize
          fields = action_fields(ct_model, action_name)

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
          return {} if custom_export?(field) || (field.field_type.to_s == "custom" && field.helper_method.present?)

          owner = field_owner(field, model)
          if owner && !field.field_name.is_a?(Array)
            return map_column_type_to_json_schema(:money) if owner.try(:monetized_attributes)&.key?(field.field_name.to_s)

            column = owner.columns_hash[field.field_name.to_s]
            enum_values = owner.defined_enums[field.field_name.to_s]
            return map_column_type_to_json_schema(column.type, enum_values:, array: column.array) if column
          end

          return {type: %w[string null]} if field.field_type.to_s.in?(%w[date datetime])

          schema = map_column_type_to_json_schema(field.field_type)
          (schema[:type] == %w[string null]) ? {} : schema
        end

        def field_owner(field, model)
          return model unless field.field_type.to_s == "association"

          reflection = model.reflect_on_association(field.association_name)
          reflection.klass if reflection && !reflection.polymorphic?
        rescue NameError
          nil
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

        def flatten_entities(entities)
          entities.flat_map do |entity|
            case entity
            when Catalyst::Models::Section then flatten_entities(entity.section_fields.map { |item| item[:object] } + entity.rows)
            when Catalyst::Models::Row then flatten_entities(entity.row_fields + entity.sections)
            else [entity]
            end
          end
        end

        def collect_fields(entity, fields, &visible)
          return if visible && entity.respond_to?(:display_if) && !visible.call(entity)

          case entity
          when Catalyst::Models::Field, Catalyst::Models::Column
            fields << entity
          when Catalyst::Models::Section
            return if entity.parent_section

            entity.section_fields.each { |item| collect_fields(item[:object], fields, &visible) }
            entity.rows.each { |row| collect_fields(row, fields, &visible) }
          when Catalyst::Models::Row
            entity.row_fields.each { |field| collect_fields(field, fields, &visible) }
            entity.sections.each { |section| collect_fields(section, fields, &visible) }
          end
        end

        def build_filter_schema(filter, filter_name, ar_model = nil)
          schema = {
            :type => (filter.filter_type == :multi_select) ? "array" : "string",
            :description => filter.placeholder || filter.display_name || filter_name.humanize,
            "x-filter-type" => filter.filter_type.to_s
          }.with_indifferent_access
          schema.merge!(range_schema(filter, schema[:description], ar_model)) if RANGE_BOUNDS.key?(filter.filter_type)
          schema[:items] = {type: "string"} if filter.filter_type == :multi_select
          return schema unless SELECT_INPUT_TYPES.include?(filter.filter_type)

          enum_values = ar_model&.defined_enums&.dig(filter_name)

          if filter.helper_method
            schema["x-helper-method"] = filter.helper_method.to_s
          elsif enum_values
            (schema[:items] || schema)[:enum] = enum_values.keys
          end
          schema
        end

        def range_schema(filter, description, ar_model)
          date_column = %i[date datetime].include?(ar_model&.columns_hash&.dig(filter.db_column_name.to_s)&.type)
          bound = RANGE_BOUNDS[date_column ? :date : filter.filter_type]
          {
            type: "object", description: "#{description} (inclusive)",
            properties: {from: bound, to: bound}, minProperties: 1, additionalProperties: false
          }
        end
      end
    end
  end
end
