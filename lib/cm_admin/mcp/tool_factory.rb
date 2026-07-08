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
        cm_model.mcp_action_list.filter_map { |action| ACTION_BUILDERS[action].build(cm_model, model) }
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

      def paginate(records, args)
        per_page = [(args['per_page'] || 20).to_i, 1].max.clamp(1, 100)
        page = [(args['page'] || 1).to_i, 1].max
        total_count = records.count
        total_pages = (total_count.to_f / per_page).ceil

        {
          'data' => records.limit(per_page).offset((page - 1) * per_page).as_json,
          'pagination' => {
            'current_page' => page,
            'per_page' => per_page,
            'total_count' => total_count,
            'total_pages' => total_pages,
            'has_more' => page < total_pages
          }
        }
      end

      def column_properties(model)
        properties = {}
        enums = model.respond_to?(:defined_enums) ? model.defined_enums : {}

        model.column_names.each do |column|
          column_type = model.columns_hash[column]&.type
          properties[column] = map_column_type_to_json_schema(column_type, enums[column])
        end

        properties['friendly_id'] = { 'type' => 'string', 'description' => 'Friendly ID if available' } if model.respond_to?(:friendly)

        if model.respond_to?(:rich_text_association_names)
          model.rich_text_association_names.each do |association_name|
            field_name = association_name.to_s.sub(/^rich_text_/, '')
            properties[field_name] = { 'type' => 'string', 'description' => 'Rich text content' }
          end
        end

        properties
      end

      def map_column_type_to_json_schema(column_type, enum_values = nil)
        schema = case column_type
                 when :integer, :bigint, :smallint then { 'type' => 'integer' }
                 when :float, :decimal then { 'type' => 'number' }
                 when :boolean then { 'type' => 'boolean' }
                 when :date, :datetime, :timestamp, :time
                   { 'type' => 'string', 'format' => column_type == :date ? 'date' : 'date-time' }
                 when :json, :jsonb then { 'type' => 'object' }
                 else { 'type' => 'string' }
                 end

        schema['enum'] = enum_values.keys if enum_values.present?
        schema
      end
    end
  end
end
