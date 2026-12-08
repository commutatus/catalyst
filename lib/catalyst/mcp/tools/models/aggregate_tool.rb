module Catalyst
  module Mcp
    module Tools
      module Models
        class AggregateTool < Base
          AGGREGATE_FUNCTIONS = ::Catalyst::Capabilities::Aggregate::AGGREGATE_FUNCTIONS

          action_suffix "aggregate"

          class << self
            def permission_action = "index"

            def configure(tool)
              tool.description tool_description(tool.ct_model)
              tool.input_schema input_schema_hash(tool.ct_model, tool.model)
              tool.output_schema output_schema_hash
            end

            def perform(args, _server_context)
              ::Catalyst::Capabilities::Aggregate.new(ct_model, source: "mcp").call(args)
            end

            private

            def input_schema_hash(ct_model, model)
              numeric_columns = numeric_columns(model)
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
              filters = ToolSchema.filters_property(ct_model)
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
              ::Catalyst::Capabilities::Aggregate.group_columns(ct_model, model)
            end

            def numeric_columns(model)
              ::Catalyst::Capabilities::Aggregate.numeric_columns(model)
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
