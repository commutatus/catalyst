module CmAdmin
  module Mcp
    module Tools
      module Models
        class AggregateTool < Base
          AGGREGATE_FUNCTIONS = %w[count sum avg min max].freeze
          NUMERIC_TYPES = %w[integer float decimal].freeze

          action_suffix "aggregate"

          class << self
            attr_accessor :numeric_columns

            def configure(tool)
              tool.numeric_columns = fetch_numeric_columns(tool.model)
              tool.description tool_description(tool.cm_model)
              tool.input_schema input_schema_hash(tool.cm_model, tool.model.column_names, tool.numeric_columns)
            end

            def perform(args, _server_context)
              records = Authorization.policy_scope(model)
              records = Filters.apply(records, model, args["filters"] || {})

              function = args["function"]
              column = args["column"]
              group_by = args["group_by"]

              validate_aggregate_params(function, column, numeric_columns)

              if group_by.present?
                perform_grouped_aggregate(records, function, column, group_by)
              else
                perform_simple_aggregate(records, function, column)
              end
            end

            private

            def input_schema_hash(cm_model, columns, numeric_columns)
              properties = {
                function: {
                  type: "string",
                  enum: AGGREGATE_FUNCTIONS,
                  description: "Aggregate function to apply"
                },
                group_by: {
                  type: "string",
                  enum: columns,
                  description: "Optional column to group results by"
                }
              }
              if numeric_columns.any?
                properties[:column] = {
                  type: "string",
                  enum: numeric_columns,
                  description: "Column to aggregate (required for #{AGGREGATE_FUNCTIONS.join(", ")}; optional for count)"
                }
              end

              filter_schema = ToolSchema.filter_schema(cm_model)
              if filter_schema[:properties].any?
                properties[:filters] = {
                  type: "object",
                  description: "Filter parameters. Use fetch_options for select filters.",
                  properties: filter_schema[:properties]
                }
              end

              {type: "object", properties: properties, required: ["function"]}
            end

            def validate_aggregate_params(function, column, numeric_columns)
              return if function == "count"

              raise ArgumentError, "Invalid aggregate function: #{function}" unless AGGREGATE_FUNCTIONS.include?(function)
              raise ArgumentError, "Column '#{column}' is required for #{function} function" if column.blank?
              unless numeric_columns.include?(column)
                raise ArgumentError, "Column '#{column}' must be numeric for #{function} function"
              end
            end

            def perform_simple_aggregate(query, function, column)
              result = case function
              when "count"
                column ? query.count(column) : query.count
              when "sum"
                query.sum(column.to_sym)
              when "avg"
                query.average(column.to_sym)
              when "min"
                query.minimum(column.to_sym)
              when "max"
                query.maximum(column.to_sym)
              end

              {function: function, column: column, result: json_number(result)}.with_indifferent_access
            end

            # Decimal sums are BigDecimal, which JSON writes as a string; grouped results are hashes of them
            def json_number(result)
              return result.transform_values { |value| json_number(value) } if result.is_a?(Hash)

              result.is_a?(BigDecimal) ? result.to_f : result
            end

            def perform_grouped_aggregate(records, function, column, group_by)
              query = records.group(group_by)
              results = perform_simple_aggregate(query, function, column)

              {function: function, column: column, group_by: group_by, results: results[:result]}
            end

            def fetch_numeric_columns(model)
              model.column_names.select do |col|
                column = model.columns_hash[col]
                next false unless column

                numeric_type = NUMERIC_TYPES.include?(column.type.to_s)
                not_array = !column.array
                not_foreign_key = !col.end_with?("_id")

                col != "id" && numeric_type && not_array && not_foreign_key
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
