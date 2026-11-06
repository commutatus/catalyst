module CmAdmin
  module Mcp
    module Tools
      module Global
        class FetchOptionsTool < Base
          tool_name "fetch_options"
          description "Fetch options for a select field or filter given its helper method name."
          input_schema({
            "type" => "object",
            "properties" => {
              "helper_method" => {"type" => "string", "description" => "The helper method name (e.g., select_options_for_currency)"},
              "model_name" => {"type" => "string", "description" => "Optional: model name (e.g., User, DemoForm)"},
              "context" => {"type" => "object", "description" => "Optional: record-like context for parent-dependent helpers"}
            },
            "required" => ["helper_method"]
          })
          annotations read_only_hint: true, idempotent_hint: true

          class << self
            def perform(args, _server_context)
              options = lookup_options(args["helper_method"], args["model_name"], args["context"])
              {
                helper_method: args["helper_method"],
                options: options.map { |k, v| {"label" => k, "value" => v.to_s} }
              }
            end

            private

            def lookup_options(helper_method, model_name = nil, context = nil)
              sym = helper_method.to_sym
              record = build_context_record(context)

              if ::CmAdmin::CustomHelper.method_defined?(sym)
                helper = build_helper_context
                return record ? helper.send(sym, record) : helper.send(sym)
              end

              if model_name.present?
                model_class = model_name.constantize
                return record ? model_class.send(sym, record) : model_class.send(sym) if model_class.respond_to?(sym)
              end

              ::CmAdmin.config.cm_admin_models.each do |model|
                klass = model.name.constantize
                next unless klass.respond_to?(sym)

                return record ? klass.send(sym, record) : klass.send(sym)
              end
              []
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
