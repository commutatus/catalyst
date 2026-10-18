module CmAdmin
  module FilterConditions
    EMPTY_FILTER_CONDITIONS = %w[is_empty is_not_empty].freeze
    RANGE_FILTER_OPERATORS = {
      greater_than: '>',
      less_than: '<',
      greater_than_or_equal_to: '>=',
      less_than_or_equal_to: '<='
    }.with_indifferent_access.freeze

    def ct_dropdown_filter_condition(column:, value: nil, condition: nil, table: table_name)
      value = nil if value == 'cm_empty'
      value = value.map { |v| v == 'cm_empty' ? nil : v } if value.is_a?(Array)

      case condition.to_s
      when 'is_not'
        where.not(table => { column => value })
      when 'is_empty'
        where(table => { column => nil })
      when 'is_not_empty'
        where.not(table => { column => nil })
      else
        where(table => { column => value })
      end
    end

    def ct_range_filter_condition(column:, value: nil, condition: nil, table: table_name)
      condition = condition.to_s
      # Keep the trailing empty bound so a partial range like "30 to " stays open-ended
      values = value&.split(' to ', -1)
      from_value = values&.first&.presence
      to_value = values&.last&.presence
      column_sql = "#{connection.quote_table_name(table)}.#{connection.quote_column_name(column)}"

      case condition
      when 'between'
        where("#{column_sql} BETWEEN ? AND ?", from_value, to_value)
      when 'not_between'
        where.not("#{column_sql} BETWEEN ? AND ?", from_value, to_value)
      when *RANGE_FILTER_OPERATORS.keys
        where("#{column_sql} #{RANGE_FILTER_OPERATORS[condition]} ?", from_value)
      when 'is', 'is_not', *EMPTY_FILTER_CONDITIONS
        ct_dropdown_filter_condition(column:, value:, condition:, table:)
      else
        where(table => { column => from_value..to_value })
      end
    end
  end
end
