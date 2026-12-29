module Catalyst
  module Mcp
    class Filters
      class << self
        def apply(records, ct_model, filters, strict: false, search: false)
          return records if filters.blank?

          definitions = ::Catalyst::Models::Action.find_by(ct_model, name: "index")&.filters.to_a
          validate!(filters, definitions, ct_model) if strict
          return records if definitions.empty?

          ::Catalyst::Models::Filter.filtered_data(transform(filters, definitions, search:), records, definitions)
        end

        def search_key(definitions)
          taken = definitions.any? { |filter| filter.filter_type != :search && filter.db_column_name.to_s == "search" }
          taken ? "text_search" : "search"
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

        def transform(filters, filter_definitions, search:)
          filters.each_with_object({}) do |(column_name, value), acc|
            filter_def = find_definition(filter_definitions, column_name.to_s, search:)
            next unless filter_def

            filter_type = filter_def.filter_type.to_s
            value = Array(value) if filter_type == "multi_select"

            if filter_type == "search"
              acc[filter_type] = value
            else
              (acc[filter_type] ||= {})[column_name] = value
            end
          end
        end

        def find_definition(definitions, name, search:)
          return definitions.find { |filter| filter.filter_type == :search } if search && name == search_key(definitions)

          matches = definitions.select { |filter| Array(filter.db_column_name).first.to_s == name }
          (matches.find { |filter| filter.filter_type != :search } if search) || matches.first
        end
      end
    end
  end
end
