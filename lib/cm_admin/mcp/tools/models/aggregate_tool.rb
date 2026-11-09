module CmAdmin
  module Mcp
    module Tools
      module Models
        class AggregateTool < Base
          AGGREGATE_FUNCTIONS = %w[count sum avg min max].freeze
          NUMERIC_TYPES = %w[integer float decimal].freeze

          action_suffix "aggregate"

          class << self
            def configure(tool)
              tool.description tool_description(tool.cm_model)
              tool.input_schema input_schema_hash(tool.cm_model, tool.model)
              tool.output_schema output_schema_hash
            end

            def perform(args, _server_context)
              Authorization.authorize!(model, model, :index)
              records = Filters.apply(Authorization.policy_scope(model), cm_model, args["filters"] || {})
              function, column, group_by = args.values_at("function", "column", "group_by")
              validate_params(function, column, group_by)

              if group_by.present?
                {function:, column:, group_by:, results: aggregate(records.group(group_by), function, column)}
              else
                {function:, column:, result: aggregate(records, function, column)}
              end
            end

            private

            def input_schema_hash(cm_model, model)
              numeric_columns = numeric_columns(model)
              properties = {
                function: {
                  type: "string",
                  enum: AGGREGATE_FUNCTIONS,
                  description: "Aggregate function to apply"
                },
                group_by: {
                  type: "string",
                  enum: group_columns(cm_model, model),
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
              filters = ToolSchema.filters_property(cm_model)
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

            # Grouping returns the distinct values of a column, so only columns the index already shows are allowed.
            def group_columns(cm_model, model)
              ToolSchema.index_properties(cm_model).keys & model.column_names
            end

            # The schema enums are the first line of defence; these checks keep column and group_by
            # from reaching the query unchecked when the tool is called without schema validation.
            def validate_params(function, column, group_by)
              raise ArgumentError, "Invalid aggregate function: #{function}" unless AGGREGATE_FUNCTIONS.include?(function)
              raise ArgumentError, "Invalid group_by column: #{group_by}" if group_by.present? && !group_columns(cm_model, model).include?(group_by)
              raise ArgumentError, "Column '#{column}' is required for #{function} function" if column.blank? && function != "count"
              if column.present? && !numeric_columns(model).include?(column)
                raise ArgumentError, "Column '#{column}' must be numeric for #{function} function"
              end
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

            # Decimal sums are BigDecimal, which JSON writes as a string; grouped results are hashes of them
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

            def tool_description(cm_model)
              "Aggregate #{cm_model.name.pluralize} with functions like count, sum, avg, min, max. " \
                "Use filters to narrow results before aggregation. " \
                "#{cm_model.name.pluralize} are defined as #{cm_model.description}"
            end
          end
        end
      end
    end
  end
end
