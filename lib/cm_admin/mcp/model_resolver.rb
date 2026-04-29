module CmAdmin
  module Mcp
    # Helpers for finding MCP-enabled CmAdmin models and applying safe ordering.
    module ModelResolver
      module_function

      def mcp_models
        ::CmAdmin.config.cm_admin_models.select(&:mcp_enabled?)
      end

      def find_model!(model_name)
        model = mcp_models.find { |m| m.name.underscore == model_name.to_s }
        raise "Model not found or MCP disabled: #{model_name}" unless model

        model
      end

      def safe_order(records, ar_model, sort_column, sort_direction)
        return records unless ar_model.column_names.include?(sort_column.to_s)
        return records unless %w[asc desc].include?(sort_direction.to_s.downcase)

        records.order(sort_column => sort_direction.to_sym)
      end
    end
  end
end
