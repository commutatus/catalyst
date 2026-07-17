module CmAdmin
  module Mcp
    module Tools
      module Global
        module FetchOptionsTool
          module_function

          def build
            ::MCP::Tool.define(
              name: 'fetch_options',
              description: 'Fetch options for a select field or filter given its helper method name.',
              input_schema: {
                'type' => 'object',
                'properties' => {
                  'helper_method' => { 'type' => 'string', 'description' => 'The helper method name (e.g., select_options_for_currency)' },
                  'model_name' => { 'type' => 'string', 'description' => 'Optional: model name (e.g., User, DemoForm)' },
                  'context' => { 'type' => 'object', 'description' => 'Optional: record-like context for parent-dependent helpers' }
                },
                'required' => ['helper_method']
              },
              annotations: { read_only_hint: true, idempotent_hint: true }
            ) do |server_context: nil, **args|
              _ = server_context
              args = args.transform_keys(&:to_s)
              options = ModelResolver.lookup_options(args['helper_method'], args['model_name'], args['context'])
              payload = {
                helper_method: args['helper_method'],
                options: options.map { |k, v| { 'label' => k, 'value' => v } }
              }
              ::MCP::Tool::Response.new([{ type: 'text', text: payload.to_json }], structured_content: payload)
            rescue StandardError => e
              ::MCP::Tool::Response.new(
                [{ type: 'text', text: { error: e.class.to_s, message: e.message }.to_json }],
                error: true
              )
            end
          end
        end
      end
    end
  end
end
