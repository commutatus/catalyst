module Catalyst
  module Mcp
    class Registry
      class << self
        def mcp_models
          ::Catalyst.config.cm_admin_models.select(&:mcp_enabled?)
        end

        def find_model!(model_name)
          mcp_models.find { |m| m.singular_route_key == model_name.to_s } || raise("Model not found or MCP disabled: #{model_name}")
        end
      end
    end
  end
end
