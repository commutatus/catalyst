module CmAdmin
  module Mcp
    module Tools
      module Models
        module AggregateTool
          AGGREGATE_FUNCTIONS = %w[count sum avg min max].freeze
          NUMERIC_TYPES = %w[integer float decimal].freeze

          module_function

          def build(cm_model, model)
            columns = model.column_names
            numeric_columns = fetch_numeric_columns(model)

            properties = {
              function: {
                type: 'string',
                enum: AGGREGATE_FUNCTIONS,
                description: 'Aggregate function to apply'
              },
              group_by: {
                type: 'string',
                enum: columns,
                description: 'Optional column to group results by'
              }
            }
            if numeric_columns.any?
              properties[:column] = {
                type: 'string',
                enum: numeric_columns,
                description: "Column to aggregate (required for #{AGGREGATE_FUNCTIONS.join(', ')}; optional for count)"
              }
            end

            filter_schema = ModelResolver.filter_schema(cm_model)
            if filter_schema[:properties].any?
              properties[:filters] = {
                type: 'object',
                description: 'Filter parameters. Use fetch_options for select filters.',
                properties: filter_schema[:properties]
              }
            end

            ToolFactory.define_tool(
              name: ToolFactory.tool_name(model, 'aggregate'),
              description: tool_description(cm_model),
              input_schema: { type: 'object', properties: properties, required: ['function'] },
              annotations: { 
                read_only_hint: true,
                idempotent_hint: true,
                destructive_hint: false,
                open_world_hint: false
              }
            ) do |args, _ctx|
              records = Authorization.policy_scope(model)
              records = ModelResolver.apply_filters(records, model, args['filters'] || {})

              function = args['function']
              column = args['column']
              group_by = args['group_by']

              validate_aggregate_params(function, column, numeric_columns)

              if group_by.present?
                perform_grouped_aggregate(records, function, column, group_by)
              else
                perform_simple_aggregate(records, function, column)
              end
            end
          end

          def validate_aggregate_params(function, column, numeric_columns)
            return if function == 'count'

            raise ArgumentError, "Invalid aggregate function: #{function}" unless AGGREGATE_FUNCTIONS.include?(function)
            raise ArgumentError, "Column '#{column}' is required for #{function} function" if column.blank?
            raise ArgumentError, "Column '#{column}' must be numeric for #{function} function" unless numeric_columns.include?(column)
          end

          def perform_simple_aggregate(query, function, column)
            result = case function
                     when 'count'
                       column ? query.count(column) : query.count
                     when 'sum'
                       query.sum(column.to_sym)
                     when 'avg'
                       query.average(column.to_sym)&.to_f
                     when 'min'
                       query.minimum(column.to_sym)
                     when 'max'
                       query.maximum(column.to_sym)
                     end

            { function: function, column: column, result: result }.with_indifferent_access
          end

          def perform_grouped_aggregate(records, function, column, group_by)
            query = records.group(group_by)
            results = perform_simple_aggregate(query, function, column)

            { function: function, column: column, group_by: group_by, results: results[:result] }
          end

          def fetch_numeric_columns(model)
            model.column_names.select do |col|
              column = model.columns_hash[col]
              next false unless column

              numeric_type = NUMERIC_TYPES.include?(column.type.to_s)
              not_array    = !column.array
              not_foreign_key = !col.end_with?('_id')

              col != 'id' && numeric_type && not_array && not_foreign_key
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
