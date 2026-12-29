module Catalyst
  module Mcp
    class Filters
      RANGE_EXAMPLES = {date: %w[2026-01-10 2026-01-20], range: %w[10 20]}.freeze
      NUMBER = /\A-?\d+(\.\d+)?\z/
      DATE = /\A\d{4}-\d{2}-\d{2}([T ]\d{2}:\d{2}.*)?\z/

      class << self
        def apply(records, ct_model, filters, strict: false, search: false)
          return records if filters.blank?

          definitions = ::Catalyst::Models::Action.find_by(ct_model, name: "index")&.filters.to_a
          validate_names!(filters, definitions, ct_model, search:) if strict || search
          validate_present!(filters) if strict
          validate_ranges!(filters, definitions, ct_model) if search
          return records if definitions.empty?

          ::Catalyst::Models::Filter.filtered_data(transform(filters, definitions, search:), records, definitions)
        end

        def search_filter(definitions)
          filter = definitions.find { |definition| definition.filter_type == :search }
          filter if filter && (filter.filter_with.present? || filter.db_column_name.any?)
        end

        private

        def validate_names!(filters, definitions, ct_model, search:)
          raise ArgumentError, "filters must be an object" unless filters.is_a?(Hash)

          known = allowed_names(definitions, search:)
          raise ArgumentError, "#{ct_model.name} does not support filters" if known.empty?

          unknown = filters.keys.map(&:to_s) - known
          raise ArgumentError, "Unknown filters for #{ct_model.name}: #{unknown.join(", ")}. Allowed: #{known.join(", ")}" if unknown.any?
        end

        def allowed_names(definitions, search:)
          return definitions.map { |f| Array(f.db_column_name).first.to_s } unless search

          names = definitions.reject { |filter| filter.filter_type == :search }.map { |filter| filter.db_column_name.to_s }
          names.unshift("search") if search_filter(definitions)
          names.uniq
        end

        def validate_present!(filters)
          blank = filters.select { |_name, value| Array(value).compact_blank.empty? }.keys
          raise ArgumentError, "Filter values must not be empty: #{blank.join(", ")}" if blank.any?
        end

        def validate_ranges!(filters, definitions, ct_model)
          filters.each do |name, value|
            filter = find_definition(definitions, name.to_s, search: true)
            next if value.blank? || !RANGE_EXAMPLES.key?(filter.filter_type) || filter.filter_with.present?
            next if valid_range?(value, bound_format(filter, ct_model))

            from, to = RANGE_EXAMPLES[filter.filter_type]
            raise ArgumentError, "Invalid value for #{name}: #{value}. Use a range such as '#{from} to #{to}', '#{from} to ' or ' to #{to}' " \
              "(keep the space), or one value such as '#{from}'"
          end
        end

        def valid_range?(value, format)
          return false unless value.is_a?(String) || value.is_a?(Numeric)

          bounds = value.to_s.split(" to ", -1)
          bounds.size <= 2 && bounds.compact_blank.all? { |bound| format.nil? || valid_bound?(bound.strip, format) }
        end

        def valid_bound?(bound, format)
          return false unless bound.match?(format)

          format != DATE || Date.valid_date?(*bound.first(10).split("-").map(&:to_i))
        end

        # A range filter may sit on a date column or a computed one, where a number is not the expected format.
        def bound_format(filter, ct_model)
          return DATE if filter.filter_type == :date

          type = ct_model.ar_model&.columns_hash&.dig(filter.db_column_name.to_s)&.type
          NUMBER if %i[integer decimal float].include?(type)
        end

        def transform(filters, filter_definitions, search:)
          filters.each_with_object({}) do |(column_name, value), acc|
            filter_def = find_definition(filter_definitions, column_name.to_s, search:)
            next unless filter_def

            filter_type = filter_def.filter_type.to_s
            value = Array(value) if filter_type == "multi_select"
            value = value.to_s if value.is_a?(Numeric) && RANGE_EXAMPLES.key?(filter_def.filter_type) && filter_def.filter_with.blank?

            if filter_type == "search"
              acc[filter_type] = value
            else
              (acc[filter_type] ||= {})[column_name] = value
            end
          end
        end

        def find_definition(definitions, name, search:)
          return definitions.find { |filter| Array(filter.db_column_name).first.to_s == name } unless search

          (search_filter(definitions) if name == "search") ||
            definitions.find { |filter| filter.filter_type != :search && filter.db_column_name.to_s == name }
        end
      end
    end
  end
end
