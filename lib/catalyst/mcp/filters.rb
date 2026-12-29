module Catalyst
  module Mcp
    class Filters
      class << self
        def apply(records, ct_model, filters, strict: false)
          return records if filters.blank?

          definitions = ::Catalyst::Models::Action.find_by(ct_model, name: "index")&.filters.to_a
          validate!(filters, definitions, ct_model) if strict
          return records if definitions.empty?

          ::Catalyst::Models::Filter.filtered_data(transform(filters, definitions), records, definitions)
        end

        private

        def validate!(filters, definitions, ct_model)
          raise ArgumentError, "filters must be an object" unless filters.is_a?(Hash)

          known = definitions.map { |f| Array(f.db_column_name).first.to_s }
          raise ArgumentError, "#{ct_model.name} does not support filters" if known.empty?

          unknown = filters.keys.map(&:to_s) - known
          raise ArgumentError, "Unknown filters for #{ct_model.name}: #{unknown.join(", ")}. Allowed: #{known.join(", ")}" if unknown.any?

          blank = filters.select { |_name, value| Array(value).compact_blank.empty? }.keys
          raise ArgumentError, "Filter values must not be empty: #{blank.join(", ")}" if blank.any?
        end

        def transform(filters, filter_definitions)
          filters.each_with_object({}) do |(column_name, value), acc|
            filter_def = filter_definitions.find { |f| Array(f.db_column_name).first.to_s == column_name.to_s }
            next unless filter_def

            filter_type = filter_def.filter_type.to_s
            value = Array(value) if filter_type == "multi_select"
            value = range_value(column_name, value) if %w[date range].include?(filter_type)

            if filter_type == "search"
              acc[filter_type] = value
            else
              (acc[filter_type] ||= {})[column_name] = value
            end
          end
        end

        # The index page sends ranges as "from to to", which the filters and custom scopes read.
        def range_value(name, value)
          from, to = value.with_indifferent_access.values_at(:from, :to) if value.is_a?(Hash)
          raise ArgumentError, "#{name} needs from, to, or both" if from.blank? && to.blank?

          [from, to].grep(String).each { |date| Date.iso8601(date) }
          "#{from} to #{to}"
        rescue Date::Error
          raise ArgumentError, "Invalid date for #{name}: use real dates as YYYY-MM-DD"
        end
      end
    end
  end
end
