module CmAdmin
  module Mcp
    # Builds MCP::Tool definitions for a single CmAdmin model. v1 supports
    # only :list and :show actions (read-only).
    module ToolFactory
      MAX_TOOL_NAME_LENGTH = 64

      module_function

      def build(model)
        ar_model = model.name.constantize
        model.mcp_action_list.filter_map do |action|
          case action
          when :list then list_tool(model, ar_model)
          when :show then show_tool(model, ar_model)
          end
        end
      end

      def list_tool(model, ar_model)
        properties = {
          'page' => { 'type' => 'integer', 'description' => 'Page number (default: 1)' },
          'per_page' => { 'type' => 'integer', 'description' => 'Records per page (default: 20, max: 100)' },
          'sort_column' => { 'type' => 'string', 'description' => 'Column to sort by' },
          'sort_direction' => { 'type' => 'string', 'enum' => %w[asc desc], 'description' => 'Sort direction' }
        }

        define_tool(
          name: tool_name(ar_model, 'list'),
          description: "List #{model.name} records with pagination and sorting.",
          input_schema: { 'type' => 'object', 'properties' => properties },
          annotations: { read_only_hint: true, idempotent_hint: true }
        ) do |args, _ctx|
          per_page = [(args['per_page'] || 20).to_i, 1].max.clamp(1, 100)
          page = [(args['page'] || 1).to_i, 1].max
          records = Authorization.policy_scope(ar_model)
          records = ModelResolver.safe_order(records, ar_model, args['sort_column'], args['sort_direction'] || 'asc') if args['sort_column']
          records.limit(per_page).offset((page - 1) * per_page).as_json
        end
      end

      def show_tool(model, ar_model)
        define_tool(
          name: tool_name(ar_model, 'show'),
          description: "Show a single #{model.name} record by ID, including nested fields and tab data.",
          input_schema: {
            'type' => 'object',
            'properties' => {
              'id' => { 'type' => 'integer', 'description' => 'Record ID' },
              'per_tab' => { 'type' => 'integer', 'description' => 'Max records per associated tab (default: 50, max: 200)' }
            },
            'required' => ['id']
          },
          annotations: { read_only_hint: true, idempotent_hint: true }
        ) do |args, _ctx|
          record = Authorization.policy_scope(ar_model).find(args['id'])
          Authorization.authorize!(ar_model, record, :show)
          per_tab = [[(args['per_tab'] || ShowSerializer::DEFAULT_PER_TAB).to_i, 1].max, 200].min
          ShowSerializer.serialize(model, record, per_tab: per_tab)
        end
      end

      def tool_name(ar_model, suffix)
        base = ar_model.name.underscore
        name = "#{base}_#{suffix}"
        return name if name.length <= MAX_TOOL_NAME_LENGTH

        keep = MAX_TOOL_NAME_LENGTH - suffix.length - 1
        "#{base[0, keep]}_#{suffix}"
      end

      def define_tool(name:, description:, input_schema:, annotations: {}, &block)
        ::MCP::Tool.define(
          name: name,
          description: description,
          input_schema: input_schema,
          annotations: annotations
        ) do |server_context: nil, **args|
          result = block.call(args.transform_keys(&:to_s), server_context)
          ::MCP::Tool::Response.new(
            [{ type: 'text', text: result.to_json }],
            structured_content: result
          )
        rescue ActiveRecord::RecordNotFound => e
          ::MCP::Tool::Response.new(
            [{ type: 'text', text: { error: 'Record not found', message: e.message }.to_json }],
            error: true
          )
        rescue ::Pundit::NotAuthorizedError => e
          ::MCP::Tool::Response.new(
            [{ type: 'text', text: { error: 'Forbidden', message: e.message }.to_json }],
            error: true
          )
        rescue StandardError => e
          Rails.logger.error "[mcp] tool #{name} error: #{e.class}: #{e.message}"
          ::MCP::Tool::Response.new(
            [{ type: 'text', text: { error: e.class.to_s, message: e.message }.to_json }],
            error: true
          )
        end
      end
    end
  end
end
