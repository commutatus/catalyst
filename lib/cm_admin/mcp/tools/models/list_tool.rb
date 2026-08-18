module CmAdmin
  module Mcp
    module Tools
      module Models
        module ListTool
          module_function

          def build(cm_model, model)
            input_schema = build_input_schema(cm_model)
            output_schema = build_output_schema(cm_model)
            ToolFactory.define_tool(
              name: ToolFactory.tool_name(model, 'list'),
              description: tool_description(cm_model),
              input_schema: { type: 'object', properties: input_schema },
              output_schema:,
              annotations: { 
                read_only_hint: true,
                idempotent_hint: true,
                destructive_hint: false,
                open_world_hint: false
              }
            ) do |args, _ctx|
              records = Authorization.policy_scope(model)
              records = ModelResolver.apply_filters(records, model, args['filters'] || {})
              if args['sort_column']
                records = ModelResolver.safe_order(records, model, args['sort_column'],
                                                   args['sort_direction'] || 'asc')
              end
              ToolFactory.paginate(records, args, cm_model: cm_model)
            end
          end

          def build_output_schema(cm_model)
            properties = ToolFactory.index_properties(cm_model)
            {
              type: 'object',
              properties: {
                data: {
                  type: 'array',
                  items: { type: 'object', properties: properties }
                },
                pagination: {
                  type: 'object',
                  properties: {
                    current_page: { type: 'integer' },
                    per_page: { type: 'integer' },
                    total_count: { type: 'integer' },
                    total_pages: { type: 'integer' },
                    has_more: { type: 'boolean' }
                  }
                }
              }
            }
          end

          def build_input_schema(model)
            sort_columns = model.sort_columns.map { |sc| sc[:column] }
            properties = {
              page: { type: 'integer', description: 'Page number (default: 1)' },
              per_page: { type: 'integer', description: 'Records per page (default: 20, max: 100)' },
              sort_column: {
                type: 'string',
                description: 'Column to sort by',
                enum: sort_columns
              },
              sort_direction: { type: 'string', enum: %w[asc desc], description: 'Sort direction' }
            }
            filter_schema = ModelResolver.filter_schema(model)
            if filter_schema[:properties].any?
              properties[:filters] = {
                type: 'object',
                description: 'Filter parameters. Use fetch_options for select filters.',
                properties: filter_schema[:properties]
              }
            end
            properties
          end

          def tool_description(cm_model)
            "List #{cm_model.name.pluralize} with pagination, filtering and sorting. " \
              "#{cm_model.name.pluralize} are defined as #{cm_model.description}"
          end
        end
      end
    end
  end
end
