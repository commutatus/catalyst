module Catalyst
  module Charts
    # Turns a data source's result into builder rows:
    #
    #   {"Open" => 3}                  => [["Open", 3]]
    #   {["Paid", "Jan"] => 3}         => [{name: "Paid", data: {"Jan" => 3}}]   (.group(a).group(b).count)
    #   [["Open", 3]]                  => unchanged
    #   [{name: "Paid", data: {...}}]  => unchanged
    #   72                             => [72]
    class Normalizer
      DEFAULT_DATE_FORMAT = "%d %b %Y".freeze
      SNAKE_CASE = /\A[a-z0-9]+(_[a-z0-9]+)+\z/

      def self.rows(data, date_format: nil)
        new(date_format:).rows(data)
      end

      def self.label(key, date_format: nil)
        new(date_format:).label(key)
      end

      def initialize(date_format: nil)
        @date_format = date_format || DEFAULT_DATE_FORMAT
      end

      def rows(data)
        case data
        when Hash then grouped?(data) ? series_from_grouped(data) : sorted_when_comparable(data).map { |key, value| [label(key), value] }
        when Array then data.map { |row| row_from(row) }
        else Array.wrap(data)
        end
      end

      # `highlight` and `colors` keys are matched by this label too.
      def label(key)
        case key
        when nil then "Other"
        when Date, Time then key.strftime(@date_format)
        when Symbol then key.to_s.humanize
        when String then key.match?(SNAKE_CASE) ? key.humanize : key
        else key
        end
      end

      private

      def grouped?(data)
        data.keys.first.is_a?(Array)
      end

      def series_from_grouped(data)
        data.each_with_object({}) do |(key, value), series|
          raise ArgumentError, "Chart data can be grouped by at most two things, got #{key.size}" unless key.size == 2

          name, category = key
          (series[label(name)] ||= {})[category] = value
        end.map { |name, values| {name:, data: labelled(values)} }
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
        row = row.merge(name: label(row[:name])) if row.key?(:name)
        return row unless row[:data].is_a?(Hash)

        row.merge(data: labelled(row[:data]))
      end

      def labelled(hash)
        sorted_when_comparable(hash).transform_keys { |key| label(key) }
      end

      # Sort numeric and date keys before labelling them, so axes stay chronological.
      def sorted_when_comparable(hash)
        keys = hash.keys
        sortable = keys.size > 1 && keys.all? { |key| key.is_a?(Numeric) || key.is_a?(Date) || key.is_a?(Time) }
        return hash unless sortable

        hash.sort_by(&:first).to_h
      rescue ArgumentError, TypeError
        hash
      end
    end
  end
end
