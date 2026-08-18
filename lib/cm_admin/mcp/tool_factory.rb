module CmAdmin
  module Mcp
    module ToolFactory
      MAX_TOOL_NAME_LENGTH = 64
      ACTION_BUILDERS = { list: :list_tool, show: :show_tool, edit: :edit_tool, update: :update_tool, add: :add_tool, create: :create_tool }.freeze

      module_function

      def build(cm_model)
        model = cm_model.name.constantize
        cm_model.mcp_action_list.filter_map { |action| send(ACTION_BUILDERS[action], cm_model, model) if ACTION_BUILDERS[action] }
      rescue StandardError => e
        Rails.logger.error "[mcp] failed to build tools for #{cm_model.name}: #{e.class}: #{e.message}"
        []
      end

      def list_tool(model, ar_model)
        properties = build_list_properties(ar_model)
        define_tool(
          name: tool_name(ar_model, 'list'),
          description: "List #{model.name} records with pagination, filtering, and sorting.",
          input_schema: { 'type' => 'object', 'properties' => properties },
          annotations: { read_only_hint: true, idempotent_hint: true }
        ) do |args, _ctx|
          records = Authorization.policy_scope(ar_model)
          records = ModelResolver.apply_filters(records, ar_model, args['filters'] || {})
          records = ModelResolver.safe_order(records, ar_model, args['sort_column'], args['sort_direction'] || 'asc') if args['sort_column']
          paginate(records, args)
        end
      end

      def show_tool(model, ar_model)
        define_tool(
          name: tool_name(ar_model, 'show'),
          description: "Show a single #{model.name} record by ID or friendly ID, including nested fields and tab data.",
          input_schema: {
            'type' => 'object',
            'properties' => {
              'id' => { 'type' => 'string', 'description' => 'Record ID or friendly ID (e.g., "123" or "CMAD-123")' },
              'per_tab' => { 'type' => 'integer', 'description' => 'Max records per associated tab (default: 50, max: 200)' }
            },
            'required' => ['id']
          },
          annotations: { read_only_hint: true, idempotent_hint: true }
        ) do |args, _ctx|
          policy_scope = Authorization.policy_scope(ar_model)
          record = if ar_model.respond_to?(:friendly)
                     policy_scope.friendly.find(args['id'])
                   else
                     policy_scope.find(args['id'])
                   end
          Authorization.authorize!(ar_model, record, :show)
          per_tab = [(args['per_tab'] || Serializers::Show::DEFAULT_PER_TAB).to_i, 1].max.clamp(1, 200)
          Serializers::Show.serialize(model, record, per_tab: per_tab)
        end
      end

      def edit_tool(model, ar_model)
        define_tool(
          name: tool_name(ar_model, 'edit'),
          description: "Edit a single #{model.name} record by ID or friendly ID, including form fields and current values.",
          input_schema: {
            'type' => 'object',
            'properties' => {
              'id' => { 'type' => 'string', 'description' => 'Record ID or friendly ID (e.g., "123" or "CMAD-123")' }
            },
            'required' => ['id']
          },
          annotations: { read_only_hint: false, idempotent_hint: false }
        ) do |args, _ctx|
          policy_scope = Authorization.policy_scope(ar_model)
          record = if ar_model.respond_to?(:friendly)
                     policy_scope.friendly.find(args['id'])
                   else
                     policy_scope.find(args['id'])
                   end
          Authorization.authorize!(ar_model, record, :edit)
          EditSerializer.serialize(model, record)
        end
      end

      def update_tool(model, ar_model)
        define_tool(
          name: tool_name(ar_model, 'update'),
          description: "Update a single #{model.name} record by ID or friendly ID with the provided field values.",
          input_schema: {
            'type' => 'object',
            'properties' => {
              'id' => { 'type' => 'string', 'description' => 'Record ID or friendly ID (e.g., "123" or "CMAD-123")' },
              'attributes' => {
                'type' => 'object',
                'description' => 'Field values to update on the record. Use field names from the edit tool response.'
              }
            },
            'required' => ['id', 'attributes']
          },
          annotations: { read_only_hint: false, idempotent_hint: false }
        ) do |args, _ctx|
          policy_scope = Authorization.policy_scope(ar_model)
          record = if ar_model.respond_to?(:friendly)
                     policy_scope.friendly.find(args['id'])
                   else
                     policy_scope.find(args['id'])
                   end
          Authorization.authorize!(ar_model, record, :edit)
          permitted = permit_params(model, args['attributes'] || {})
          record.assign_attributes(permitted)
          record.save!
          record.as_json
        end
      end

      def add_tool(model, ar_model)
        define_tool(
          name: tool_name(ar_model, 'add'),
          description: "Get the form schema for creating a new #{model.name} record, including form fields and validation rules.",
          input_schema: {
            'type' => 'object',
            'properties' => {}
          },
          annotations: { read_only_hint: true, idempotent_hint: true }
        ) do |_args, _ctx|
          new_record = ar_model.new
          Authorization.authorize!(ar_model, new_record, :new)
          CreateSerializer.serialize(model, new_record)
        end
      end

      def create_tool(model, ar_model)
        define_tool(
          name: tool_name(ar_model, 'create'),
          description: "Create a new #{model.name} record with the provided field values.",
          input_schema: {
            'type' => 'object',
            'properties' => {
              'attributes' => {
                'type' => 'object',
                'description' => 'Field values to set on the new record. Use field names from the add tool response.'
              }
            },
            'required' => ['attributes']
          },
          annotations: { read_only_hint: false, idempotent_hint: false }
        ) do |args, _ctx|
          new_record = ar_model.new
          Authorization.authorize!(ar_model, new_record, :new)
          permitted = permit_params(model, args['attributes'] || {})
          new_record.assign_attributes(permitted)
          new_record.save!
          new_record.as_json
        end
      end

      def permit_params(model, attributes)
        return {} unless attributes.is_a?(Hash)

        ActionController::Parameters.new(attributes).permit(*model.permittable_fields)
      end

      def build_list_properties(model)
        sort_columns = model.sort_columns.map { |sc| sc[:column] }
        properties = {
          page: { 'type' => 'integer', 'description' => 'Page number (default: 1)' },
          per_page: { 'type' => 'integer', 'description' => 'Records per page (default: 20, max: 100)' },
          sort_column: {
            'type' => 'string',
            'description' => 'Column to sort by',
            'enum' => sort_columns
          },
          sort_direction: { 'type' => 'string', 'enum' => %w[asc desc], 'description' => 'Sort direction' }
        }
        filter_schema = ModelResolver.filter_schema(model)
        if filter_schema[:properties].any?
          properties[:filters] = {
            'type' => 'object',
            'description' => 'Filter parameters. Use fetch_options for select filters.',
            'properties' => filter_schema[:properties]
          }
        end
        properties
      end

      def tool_name(ar_model, suffix)
        base = ar_model.name.underscore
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
