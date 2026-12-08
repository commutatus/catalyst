module Catalyst
  module Capabilities
    class Aggregate < Base
      AGGREGATE_FUNCTIONS = %w[count sum avg min max].freeze
      NUMERIC_TYPES = %w[integer float decimal].freeze

      def perform(args)
        Catalyst::Authorization.authorize!(model.name, model, :index, missing: :deny)
        records = Catalyst::Authorization.policy_scope(model.name, :index, missing: :none)
        records = Filters.apply(records, ct_model, args["filters"] || {})
        function, column, group_by = args.values_at("function", "column", "group_by")
        validate_params(function, column, group_by)

        if group_by.present?
          {function:, column:, group_by:, results: aggregate(records.group(group_by), function, column)}
        else
          {function:, column:, result: aggregate(records, function, column)}
        end
      end

      def self.group_columns(ct_model, model)
        ToolSchema.index_properties(ct_model).keys & model.column_names
      end

      def validate_params(function, column, group_by)
        raise ArgumentError, "Invalid aggregate function: #{function}" unless AGGREGATE_FUNCTIONS.include?(function)
        raise ArgumentError, "Invalid group_by column: #{group_by}" if group_by.present? && !self.class.group_columns(ct_model, model).include?(group_by)
        raise ArgumentError, "Column '#{column}' is required for #{function} function" if column.blank? && function != "count"
        if column.present? && !self.class.numeric_columns(model).include?(column)
          raise ArgumentError, "Column '#{column}' must be numeric for #{function} function"
        end
      end

      def aggregate(query, function, column)
        result = case function
        when "count" then column.present? ? query.count(column) : query.count
        when "sum" then query.sum(column)
        when "avg" then query.average(column)
        when "min" then query.minimum(column)
        when "max" then query.maximum(column)
        end
        json_number(result)
      end

      def json_number(result)
        return result.transform_values { |value| json_number(value) } if result.is_a?(Hash)

        result.is_a?(BigDecimal) ? result.to_f : result
      end

      def self.numeric_columns(model)
        model.column_names.select do |name|
          column = model.columns_hash[name]
          name != "id" && !name.end_with?("_id") && NUMERIC_TYPES.include?(column.type.to_s) && !column.array
        end
      end
    end
  end
end
