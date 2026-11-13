module CmAdmin
  module Charts
    # Turns whatever a chart's data source returns into the rows the builders work with, so a data
    # method can return a query result as it is:
    #
    #   {"Open" => 3}                  => [["Open", 3]]
    #   {["Paid", "Jan"] => 3}         => [{name: "Paid", data: {"Jan" => 3}}]   (.group(a).group(b).count)
    #   [["Open", 3]]                  => unchanged
    #   [{name: "Paid", data: {...}}]  => unchanged
    #   72                             => [72]
    #
    # Labels are tidied on the way: dates are formatted, nil becomes "Other" and snake_case keys
    # such as enum values are humanised.
    class Normalizer
      DEFAULT_DATE_FORMAT = "%d %b %Y".freeze
      SNAKE_CASE = /\A[a-z0-9]+(_[a-z0-9]+)+\z/

      def self.rows(data, date_format: nil)
        new(date_format:).rows(data)
      end

      def initialize(date_format: nil)
        @date_format = date_format || DEFAULT_DATE_FORMAT
      end

      def rows(data)
        case data
        when Hash then grouped?(data) ? series_from_grouped(data) : data.map { |key, value| [label(key), value] }
        when Array then data.map { |row| row_from(row) }
        else Array.wrap(data)
        end
      end

      private

      def grouped?(data)
        data.keys.first.is_a?(Array)
      end

      def series_from_grouped(data)
        data.each_with_object({}) do |(key, value), series|
          raise ArgumentError, "Chart data can be grouped by at most two things, got #{key.size}" unless key.size == 2

          name, category = key.map { |part| label(part) }
          (series[name] ||= {})[category] = value
        end.map { |name, values| {name:, data: values} }
      end

      def row_from(row)
        case row
        when Hash then named_series(row)
        when Array then (row.size == 2) ? [label(row.first), row.last] : row
        else row
        end
      end

      def named_series(row)
        row = row.symbolize_keys
        return row unless row[:data].is_a?(Hash)

        row.merge(name: label(row[:name]), data: row[:data].transform_keys { |key| label(key) })
      end

      def label(key)
        case key
        when nil then "Other"
        when Date, Time then key.strftime(@date_format)
        when Symbol then key.to_s.humanize
        when String then key.match?(SNAKE_CASE) ? key.humanize : key
        else key
        end
      end
    end
  end
end
