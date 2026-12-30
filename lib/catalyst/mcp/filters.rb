module Catalyst
  module Mcp
    class Filters
      class << self
        def apply(records, ct_model, filters, strict: false, search: false)
          return records if filters.blank?

          definitions = definitions(ct_model)
          validate_names!(filters, definitions, ct_model, search:) if strict || search
          validate_present!(filters) if strict
          return records if definitions.empty?

          ::Catalyst::Models::Filter.filtered_data(transform(filters, definitions, search:), records, definitions)
        end

        def definitions(ct_model)
          filters = ::Catalyst::Models::Action.find_by(ct_model, name: "index")&.filters.to_a
          hidden = ToolSchema.hidden_fields(ct_model)
          return filters if hidden.empty?

          columns = ToolSchema.hidden_columns(ct_model)
          filters.filter_map do |filter|
            next without_hidden_columns(filter, columns, hidden) if filter.filter_type == :search

            filter unless columns.include?(filter.db_column_name.to_s)
          end
        end

        def search_filter(definitions)
          filter = definitions.find { |definition| definition.filter_type == :search }
          filter if filter && (filter.filter_with.present? || filter.db_column_name.any?)
        end

        private

        def without_hidden_columns(filter, columns, hidden)
          associated = hidden.select { |field| field.field_type.to_s == "association" }
            .map { |field| [field.association_name.to_s.singularize, field.field_name.to_s] }
          filter.dup.tap do |copy|
            copy.db_column_name = Array(filter.db_column_name).filter_map do |column|
              next (column unless columns.include?(column.to_s)) unless column.is_a?(Hash)

              column.to_h { |table, names| [table, Array(names).reject { |name| associated.include?([table.to_s.singularize, name.to_s]) }] }
                .compact_blank.presence
            end
          end
        end

        def validate_names!(filters, definitions, ct_model, search:)
          raise ArgumentError, "filters must be an object" unless filters.is_a?(Hash)

          known = allowed_names(definitions, search:)
          raise ArgumentError, "#{ct_model.name} does not support filters" if known.empty?

          unknown = filters.keys.map(&:to_s) - known
          raise ArgumentError, "Unknown filters for #{ct_model.name}: #{unknown.join(", ")}. Allowed: #{known.join(", ")}" if unknown.any?
        end

        def allowed_names(definitions, search:)
          names = definitions.reject { |filter| filter.filter_type == :search }.map { |filter| filter.db_column_name.to_s }
          names.unshift("search") if search && search_filter(definitions)
          names.uniq
        end

        def validate_present!(filters)
          blank = filters.select { |_name, value| Array(value).compact_blank.empty? }.keys
          raise ArgumentError, "Filter values must not be empty: #{blank.join(", ")}" if blank.any?
        end

        def transform(filters, filter_definitions, search:)
          filters.each_with_object({}) do |(column_name, value), acc|
            filter_def = find_definition(filter_definitions, column_name.to_s, search:)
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

        def range_value(name, value)
          from, to = value.with_indifferent_access.values_at(:from, :to) if value.is_a?(Hash)
          raise ArgumentError, "#{name} needs from, to, or both" if from.blank? && to.blank?

          [from, to].grep(String).each { |date| Date.iso8601(date) }
          raise ArgumentError, "Invalid range for #{name}: from is after to" if from.present? && to.present? && from > to

          "#{from} to #{to}"
        rescue Date::Error
          raise ArgumentError, "Invalid date for #{name}"
        end

        def find_definition(definitions, name, search:)
          (search_filter(definitions) if search && name == "search") ||
            definitions.find { |filter| filter.filter_type != :search && filter.db_column_name.to_s == name }
        end
      end
    end
  end
end
