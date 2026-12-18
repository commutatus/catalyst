require "catalyst/testing/dsl"
require "catalyst/testing/paths"

module Catalyst
  module Testing
    # Turns DSL names and plain Ruby values into the query an index page understands.
    class IndexRequest
      DIRECTIONS = %w[asc desc].freeze
      VIEW_TYPES = %w[kanban card table].freeze

      def initialize(model, search: nil, filters: {}, advanced: nil, sort: nil, page: nil, per_page: nil, default_filters: true, view_type: nil)
        @ct_model = Dsl.model(model)
        @action = Dsl.action(@ct_model, :index)
        @search = search
        @filters = filters || {}
        @advanced = Array(advanced)
        @sort = sort || {}
        @page = page
        @per_page = per_page
        @default_filters = default_filters
        @view_type = normalize_view_type(view_type)
      end

      def path = Paths.action(@ct_model, @action)

      def params
        {
          # Encoded like the page does it, which keeps nil and array values intact.
          filters: Catalyst::Utils.encode_filter_params(filter_params),
          sort: sort_params.presence,
          page: @page,
          per_page: per_page_param,
          view_type: @view_type,
          # Without this the engine fills every unset filter with its default_value.
          clear_filters: (@default_filters ? nil : true)
        }.compact
      end

      private

      def normalize_view_type(value)
        return if value.nil?
        raise ArgumentError, "view_type must be one of #{VIEW_TYPES.map { |type| ":#{type}" }.join(", ")}, got #{value.inspect}" unless VIEW_TYPES.include?(value.to_s)

        value.to_s
      end

      def filter_params
        encoded = @filters.each_with_object({}) do |(name, value), result|
          filter = Dsl.filter(@ct_model, @action, name)
          (result[filter.filter_type] ||= {})[filter.db_column_name] = encode(filter, value)
        end
        encoded[:search] = @search.to_s if @search && Dsl.search_filter(@ct_model, @action)
        encoded[:advanced] = @advanced.map { |condition| advanced_condition(**condition) } if @advanced.any?
        encoded
      end

      def advanced_condition(filter:, condition:, value: nil, operator: :and)
        declared = Dsl.filter(@ct_model, @action, filter)
        conditions = Catalyst::Models::Filter::OPERATORS_BY_FILTER_TYPE[declared.filter_type] || Catalyst::Models::Filter::DEFAULT_OPERATORS
        unless conditions.include?(condition.to_sym)
          raise ArgumentError, "A #{declared.filter_type} filter has no condition :#{condition}. " \
            "Available: #{conditions.map { |name| ":#{name}" }.join(", ")}"
        end

        {filter_name: declared.db_column_name, filter_type: declared.filter_type, operator:, condition:,
         value: value.nil? ? nil : encode(declared, value)}
      end

      def encode(filter, value)
        case filter.filter_type
        when :multi_select then Array(value).map { |item| scalar(item) }
        when :date, :range then value.is_a?(Range) ? "#{bound(value.begin)} to #{bound(value.end)}" : value.to_s
        else scalar(value)
        end
      end

      def scalar(value) = value.is_a?(ActiveRecord::Base) ? value.id.to_s : value.to_s

      # The date picker sends whole dates, so a time would test a query the page cannot produce.
      def bound(value)
        return value.iso8601 if value.instance_of?(Date)
        return value.to_s unless value.respond_to?(:strftime)

        raise ArgumentError, "Date filters take a range of dates, got #{value.class}: use Date.current or value.to_date"
      end

      def sort_params
        @sort.to_h do |column, direction|
          sort = Dsl.sort(@ct_model, column)
          unless DIRECTIONS.include?(direction.to_s)
            raise ArgumentError, "Sort direction for :#{column} must be :asc or :desc, got #{direction.inspect}"
          end

          [sort.column, {dir: direction.to_s, type: sort.datatype}.compact]
        end
      end

      def per_page_param
        return if @per_page.nil?

        options = defined?(::PER_PAGE_OPTIONS) ? ::PER_PAGE_OPTIONS : [10, 20, 50, 100]
        return @per_page if options.include?(@per_page.to_i)

        raise ArgumentError, "per_page must be one of #{options.join(", ")}, got #{@per_page.inspect}"
      end
    end
  end
end
