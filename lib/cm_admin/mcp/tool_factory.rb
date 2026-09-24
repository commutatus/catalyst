module CmAdmin
  module Mcp
    module ToolFactory
      MAX_TOOL_NAME_LENGTH = 64
      ACTION_BUILDERS = {
        list: Tools::Models::ListTool,
        get: Tools::Models::GetTool,
        aggregate: Tools::Models::AggregateTool
      }.freeze

      module_function

      def build(cm_model)
        model = cm_model.name.constantize
        cm_model.available_mcp_actions.filter_map { |action| ACTION_BUILDERS[action].build(cm_model, model) }
      rescue StandardError => e
        Rails.logger.error "[mcp] failed to build tools for #{cm_model.name}: #{e.class}: #{e.message}"
        []
      end

      def tool_name(model, suffix)
        base = model.name.underscore
        name = "#{base}_#{suffix}"
        return name if name.length <= MAX_TOOL_NAME_LENGTH

        keep = MAX_TOOL_NAME_LENGTH - suffix.length - 1
        "#{base[0, keep]}_#{suffix}"
      end

      def define_tool(name:, description:, input_schema:, output_schema: nil, annotations: {}, &block)
        ::MCP::Tool.define(
          name: name,
          description: description,
          input_schema: input_schema,
          output_schema: output_schema,
          annotations: annotations
        ) do |server_context: nil, **args|
          response = lambda do |data, error: false|
            ::MCP::Tool::Response.new(
              [{ type: 'text', text: data.to_json }],
              error:,
              structured_content: error ? nil : data
            )
          end

          result = block.call(args.transform_keys(&:to_s), server_context)
          response.call(result)
        rescue ActiveRecord::RecordNotFound => e
          response.call({ error: 'Record not found', message: e.message }, error: true)
        rescue ::Pundit::NotAuthorizedError => e
          response.call({ error: 'Forbidden', message: e.message }, error: true)
        rescue StandardError => e
          Rails.logger.error "[mcp] tool #{name} error: #{e.class}: #{e.message}"
          response.call({ error: e.class.to_s, message: e.message }, error: true)
        end
      end

      def paginate(records, args, cm_model: nil)
        per_page = [(args['per_page'] || 20).to_i, 1].max.clamp(1, 100)
        page = [(args['page'] || 1).to_i, 1].max
        total_count = records.count
        total_pages = (total_count.to_f / per_page).ceil
        page_records = records.limit(per_page).offset((page - 1) * per_page)
        data = if cm_model
                 page_records.map { |record| Serializers::FieldValue.record_with_fields(record, cm_model, :index) }
               else
                 page_records.as_json
               end

        {
          data:,
          pagination: {
            current_page: page,
            per_page: per_page,
            total_count: total_count,
            total_pages: total_pages,
            has_more: page < total_pages
          }
        }
      end

      def index_properties(cm_model)
        Serializers::FieldSchema.index_properties(cm_model)
      end

      def show_properties(cm_model)
        Serializers::FieldSchema.show_properties(cm_model)
      end
    end
  end
end
