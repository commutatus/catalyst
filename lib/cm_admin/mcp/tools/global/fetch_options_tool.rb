module CmAdmin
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
              options = table_select_field(args["helper_method"])&.option_pairs(options) || options
              {
                helper_method: args["helper_method"],
                options: options.map { |option| option_pair(option) }
              }
            end

            private

            # A table_select's helper returns records, not [label, value] pairs; its
            # field knows how to read them.
            def table_select_field(helper_method)
              ::CmAdmin.config.cm_admin_models.each do |cm_model|
                %i[new edit].each do |action|
                  entry = ::CmAdmin::Mcp::FormInput.for_form_action(cm_model, action).entries.find do |candidate|
                    candidate.field.table_select? && candidate.field.helper_method.to_s == helper_method.to_s
                  end
                  return entry.field if entry
                end
              end
              nil
            end

            def option_pair(option)
              label, value = option.is_a?(Array) ? option : [option, option]
              {"label" => label.to_s, "value" => value.to_s}
            end

            def lookup_options(helper_method, context = nil)
              return [] unless ::Current.user.try(:cm_role)

              sym = helper_method.to_sym
              return [] unless ::CmAdmin::CustomHelper.method_defined?(sym)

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
              helper = Object.new.extend(::CmAdmin::CustomHelper)
              helper.define_singleton_method(:params) { ActionController::Parameters.new }
              helper
            end
          end
        end
      end
    end
  end
end
