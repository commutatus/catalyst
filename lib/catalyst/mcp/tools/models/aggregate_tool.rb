module Catalyst
  module Mcp
    module Tools
      module Models
        class AggregateTool < Base
          AGGREGATE_FUNCTIONS = %w[count sum avg min max].freeze
          NUMERIC_TYPES = %w[integer float decimal].freeze

          action_suffix "aggregate"

          class << self
            def permission_action = "index"

            def configure(tool)
              tool.description tool_description(tool.ct_model)
              tool.input_schema input_schema_hash(tool.ct_model, tool.model)
              tool.output_schema output_schema_hash
            end

            def perform(args, _server_context)
              Catalyst::Authorization.authorize!(model.name, model, :index)
              records = Catalyst::Authorization.records_for(model.name, :index, listing: ct_model.find_action("index"))
              records = Filters.apply(records, ct_model, args["filters"] || {}, search: true)
              records = without_distinct(records)
              function, column, group_by = args.values_at("function", "column", "group_by")
              validate_params(function, column, group_by)

              if group_by.present?
                {function:, column:, group_by:, results: aggregate(records.group(group_by), function, column)}
              else
                {function:, column:, result: aggregate(records, function, column)}
              end
            end

            private

            # Searching association columns selects distinct rows, which would make sum and avg skip repeated values.
            def without_distinct(records)
              records.distinct_value ? model.unscoped.where(id: records.reorder(nil).select(:id)) : records
            end

            def input_schema_hash(ct_model, model)
              numeric_columns = declared_numeric_columns(ct_model, model)
              properties = {
                function: {
                  type: "string",
                  enum: AGGREGATE_FUNCTIONS,
                  description: "Aggregate function to apply"
                },
                group_by: {
                  type: "string",
                  enum: group_columns(ct_model, model),
                  description: "Optional column declared in the index to group results by"
                }
              }
              if numeric_columns.any?
                properties[:column] = {
                  type: "string",
                  enum: numeric_columns,
                  description: "Column to aggregate (required for #{AGGREGATE_FUNCTIONS.join(", ")}; optional for count)"
                }
              end
              filters = ToolSchema.filters_property(ct_model, search: true)
              properties[:filters] = filters if filters

              {type: "object", properties: properties, required: ["function"]}
            end

            def output_schema_hash
              number = {type: %w[number null]}
              {
                type: "object",
                properties: {
                  function: {type: "string"},
                  column: {type: %w[string null]},
                  group_by: {type: "string"},
                  result: number,
                  results: {type: "object", additionalProperties: number}
                },
                required: ["function"]
              }
            end

            def group_columns(ct_model, model)
              ToolSchema.index_properties(ct_model).keys & model.column_names - ToolSchema.hidden_columns(ct_model) - helper_columns(ct_model, model)
            end

            # Grouping returns stored values, not the text a custom column's helper displays.
            def helper_columns(ct_model, model)
              custom = ct_model.available_fields[:index].select { |field| field.field_type.to_s == "custom" && field.helper_method.present? }
              custom.map { |field| field.field_name.to_s }.reject do |name|
                model.defined_enums.key?(name) || name.end_with?("_id") || model.columns_hash[name]&.type == :boolean
              end
            end

            def hidden_columns
              declared = ct_model.available_fields[:index]
              (declared - RecordSerializer.visible_fields(ct_model, :index)).map { |field| ToolSchema.field_key(field) }
            end

            def validate_params(function, column, group_by)
              hidden = hidden_columns
              raise ArgumentError, "Invalid aggregate function: #{function}" unless AGGREGATE_FUNCTIONS.include?(function)
              raise ArgumentError, "Invalid group_by column: #{group_by}" if group_by.present? && !(group_columns(ct_model, model) - hidden).include?(group_by)
              raise ArgumentError, "Column '#{column}' is required for #{function} function" if column.blank? && function != "count"
              return if column.blank?
              raise ArgumentError, "Column '#{column}' must be numeric for #{function} function" unless numeric_columns(model).include?(column)
              raise ArgumentError, "Invalid column: #{column}" unless visible_numeric_columns.include?(column)
            end

            def aggregate(query, function, column)
              result = case function
              when "count" then column.present? ? query.count(column) : query.count
              when "sum" then query.sum(column)
              when "avg" then query.average(column)
              when "min" then query.minimum(column)
              when "max" then query.maximum(column)
              end
              json_number(result)
            end

            def json_number(result)
              return result.transform_values { |value| json_number(value) } if result.is_a?(Hash)

              result.is_a?(BigDecimal) ? result.to_f : result
            end

            def numeric_columns(model)
              model.column_names.select do |name|
                column = model.columns_hash[name]
                name != "id" && !name.end_with?("_id") && NUMERIC_TYPES.include?(column.type.to_s) && !column.array
              end
            end

            # Numeric columns behind a field the index or show page declares.
            def declared_numeric_columns(ct_model, model)
              fields = ct_model.available_fields[:index] + ToolSchema.action_fields(ct_model, :show)
              numeric_columns(model) & fields.flat_map { |field| backing_columns(model, field) } - ToolSchema.hidden_columns(ct_model)
            end

            # Columns this user sees on every record; record-dependent conditions count as hidden.
            def visible_numeric_columns
              index = ct_model.available_fields[:index]
              shown = RecordSerializer.visible_fields(ct_model, :index)
              fields = shown + ToolSchema.action_fields(ct_model, :show) { |entity| shown_without_record?(entity) }
              hidden = (index - shown).flat_map { |field| backing_columns(model, field) }
              numeric_columns(model) & fields.flat_map { |field| backing_columns(model, field) } - hidden - ToolSchema.hidden_columns(ct_model)
            end

            def shown_without_record?(entity)
              (entity.display_if.nil? || entity.display_if.call(nil)) ? true : false
            rescue
              false
            end

            # The database column a field reads: itself, or `<name>_cents` for a money-rails field.
            def backing_columns(model, field)
              return [] if field.respond_to?(:field_type) && field.field_type.to_s == "association"

              name = field.field_name.to_s
              [name, model.try(:monetized_attributes)&.[](name)].compact
            end

            def tool_description(ct_model)
              "Aggregate #{ct_model.name.pluralize} with functions like count, sum, avg, min, max. " \
                "Use filters to narrow results before aggregation. " \
                "#{ct_model.name.pluralize} are defined as #{ct_model.description}"
            end
          end
        end
      end
    end
  end
end
