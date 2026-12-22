module Catalyst
  module FilterConditions
    EMPTY_FILTER_CONDITIONS = %w[is_empty is_not_empty].freeze
    RANGE_FILTER_OPERATORS = {
      greater_than: :gt,
      less_than: :lt,
      greater_than_or_equal_to: :gteq,
      less_than_or_equal_to: :lteq
    }.with_indifferent_access.freeze

    def ct_dropdown_filter_condition(column:, value: nil, condition: nil, table: table_name)
      value = nil if value == "ct_empty"
      value = value.map { |v| (v == "ct_empty") ? nil : v } if value.is_a?(Array)
      return all if value.respond_to?(:empty?) && value.empty? && EMPTY_FILTER_CONDITIONS.exclude?(condition.to_s)

      case condition.to_s
      when "is_not"
        where.not(table => {column => value})
      when "is_empty"
        where(table => {column => nil})
      when "is_not_empty"
        where.not(table => {column => nil})
      else
        where(table => {column => value})
      end
    end

    # String filter conditions. All matches are case-insensitive and the value is
    # matched literally (% _ \ are escaped, not treated as wildcards). The
    # negated conditions also match NULL rows. A blank value is treated as no
    # filter except for the empty checks, which take no value.
    def ct_string_filter_condition(column:, value: nil, condition: nil, table: table_name)
      condition = condition.to_s.presence || "contains"
      value = value.to_s.strip
      return all if value.blank? && EMPTY_FILTER_CONDITIONS.exclude?(condition)

      column_sql = "#{connection.quote_table_name(table)}.#{connection.quote_column_name(column)}::TEXT"
      escaped_value = sanitize_sql_like(value)

      case condition
      when "is"
        where("#{column_sql} ILIKE ?", escaped_value)
      when "is_not"
        where("#{column_sql} NOT ILIKE ? OR #{column_sql} IS NULL", escaped_value)
      when "does_not_contain"
        where("#{column_sql} NOT ILIKE ? OR #{column_sql} IS NULL", "%#{escaped_value}%")
      when "is_empty"
        where("#{column_sql} IS NULL OR #{column_sql} = ''")
      when "is_not_empty"
        where("#{column_sql} IS NOT NULL AND #{column_sql} != ''")
      else # 'contains' — the standard filter bar applies a contains match
        where("#{column_sql} ILIKE ?", "%#{escaped_value}%")
      end
    end

    def ct_range_filter_condition(column:, value: nil, condition: nil, table: table_name)
      condition = condition.to_s
      from_value, to_value = ct_range_values(value)
      column_sql = "#{connection.quote_table_name(table)}.#{connection.quote_column_name(column)}"

      case condition
      when "between"
        where("#{column_sql} BETWEEN ? AND ?", from_value, to_value)
      when "not_between"
        where.not("#{column_sql} BETWEEN ? AND ?", from_value, to_value)
      when "is", "is_not", *EMPTY_FILTER_CONDITIONS
        ct_dropdown_filter_condition(column:, value:, condition:, table:)
      when *RANGE_FILTER_OPERATORS.keys
        where(Arel::Table.new(table)[column].public_send(RANGE_FILTER_OPERATORS[condition], from_value))
      else
        where(table => {column => from_value..to_value})
      end
    end

    private

    def ct_range_values(value)
      values = value&.split(" to ", -1).to_a.map(&:presence)
      [values.first, values.last].map.with_index do |bound, index|
        next bound unless bound&.match?(/\A\d{4}-\d{2}-\d{2}\z/)

        Date.parse(bound).public_send(index.zero? ? :beginning_of_day : :end_of_day)
      rescue Date::Error
        bound
      end
    end
  end
end
