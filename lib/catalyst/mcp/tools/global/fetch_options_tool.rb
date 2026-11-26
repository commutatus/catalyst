module Catalyst
  module Mcp
    module Tools
      module Global
        class FetchOptionsTool < Base
          tool_name "fetch_options"
          description "Fetch options for a select field or filter given its helper method name."
          input_schema({
            type: "object",
            properties: {
              helper_method: {type: "string", description: "The helper method name (e.g., select_options_for_currency)"},
              context: {type: "object", description: "Optional: record-like context for parent-dependent helpers"}
            },
            required: ["helper_method"]
          })
          output_schema({
            "type" => "object",
            "properties" => {
              "helper_method" => {"type" => "string"},
              "options" => {
                "type" => "array",
                "items" => {
                  "type" => "object",
                  "properties" => {"label" => {"type" => "string"}, "value" => {"type" => "string"}},
                  "required" => %w[label value]
                }
              }
            },
            "required" => %w[helper_method options]
          })
          annotations read_only_hint: true, idempotent_hint: true

          class << self
            def perform(args, _server_context)
              options = lookup_options(args["helper_method"], args["context"])
              {
                helper_method: args["helper_method"],
                options: options.map { |option| option_pair(option) }
              }
            end

            private

            def option_pair(option)
              label, value = option.is_a?(Array) ? option : [option, option]
              {"label" => label.to_s, "value" => value.to_s}
            end

            def lookup_options(helper_method, context = nil)
              return [] unless ::Current.user.try(:cm_role)

              sym = helper_method.to_sym
              return [] unless ::Catalyst::FilterOptionsHelper.method_defined?(sym) ||
                ::Catalyst::CustomHelper.method_defined?(sym)

              record = build_context_record(context)
              helper = build_helper_context
              record ? helper.send(sym, record) : helper.send(sym)
            rescue => e
              Rails.logger.error "[mcp] lookup_options error for #{helper_method}: #{e.message}"
              []
            end

            def build_context_record(context)
              return nil if context.blank?

              OpenStruct.new(context.is_a?(Hash) ? context : context.to_h)
            end

            def build_helper_context
              helper = Object.new.extend(::Catalyst::FilterOptionsHelper, ::Catalyst::CustomHelper)
              helper.define_singleton_method(:params) { ActionController::Parameters.new }
              helper
            end
          end
        end
      end
    end
  end
end
