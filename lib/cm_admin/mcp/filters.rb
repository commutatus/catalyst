module CmAdmin
  module Mcp
    class Filters
      class << self
        def apply(records, ar_model, filters)
          return records if filters.blank?

          cm_model = ::CmAdmin.config.cm_admin_models.find { |m| m.name == ar_model.name }
          index_action = cm_model && ::CmAdmin::Models::Action.find_by(cm_model, name: "index")
          return records unless index_action&.filters&.any?

          ::CmAdmin::Models::Filter.filtered_data(transform(filters, index_action.filters), records, index_action.filters)
        end

        private

        def transform(filters, filter_definitions)
          filters.each_with_object({}) do |(column_name, value), acc|
            filter_def = filter_definitions.find { |f| Array(f.db_column_name).first.to_s == column_name.to_s }
            next unless filter_def

            filter_type = filter_def.filter_type.to_s
            value = Array(value) if filter_type.to_s == "multi_select"

            if filter_type == "search"
              acc[filter_type] = value
            else
              (acc[filter_type] ||= {})[column_name] = value
            end
          end
        end
      end
    end
  end
end
