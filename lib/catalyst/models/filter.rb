require_relative "../dsl_constants"
require_relative "utils/helpers"
require_relative "fetch_config"

module Catalyst
  module Models
    class Filter
      include Utils::Helpers

      attr_accessor :db_column_name, :filter_type, :placeholder, :filter_with, :helper_method,
        :display_name, :active_by_default, :allow_empty_option, :display_if, :default_value,
        :allow_select_all_option
      attr_reader :badge_class
      attr_writer :fetch_config

      SELECT_ALL_VALUE = "ct_select_all".freeze
      DEPRECATED_FIELDS = DslConstants::DEPRECATED_FILTER_OPTIONS
      VALID_FILTER_TYPES = DslConstants::FILTER_TYPES
      DEFAULT_SEARCH_FILTER_COLUMNS = DslConstants::SEARCH_FILTER_COLUMNS
      FILTER_METHOD_TYPES = {
        date: "date_and_range",
        range: "date_and_range",
        single_select: "dropdown",
        multi_select: "dropdown",
        advanced: "advanced",
        search: "search",
        string: "string"
      }.with_indifferent_access.freeze
      OPERATORS_BY_FILTER_TYPE = {
        range: %i[between not_between is is_not greater_than less_than greater_than_or_equal_to less_than_or_equal_to
          is_empty is_not_empty],
        single_select: %i[is is_not is_empty is_not_empty],
        multi_select: %i[is is_not is_empty is_not_empty],
        date: %i[between not_between is_empty is_not_empty],
        string: %i[is is_not contains does_not_contain is_empty is_not_empty]
      }.with_indifferent_access.freeze
      OPERATOR_VALUE_MODES = {
        between: :range,
        not_between: :range,
        is_empty: :none,
        is_not_empty: :none
      }.with_indifferent_access.freeze
      DEFAULT_OPERATOR_BY_FILTER_TYPE = {
        range: :between,
        single_select: :is,
        multi_select: :is,
        date: :between,
        string: :contains
      }.with_indifferent_access.freeze
      DEFAULT_OPERATORS = %i[is is_not].freeze

      def initialize(db_column_name:, filter_type:, options: {})
        if db_column_name.is_a?(Array) && db_column_name.size > 1 && !filter_type.to_sym.eql?(:search)
          raise TypeError,
            "Can't have array of multiple columns for #{filter_type} filter"
        end
        unless VALID_FILTER_TYPES.include?(filter_type.to_sym)
          raise ArgumentError,
            "Kindly select a valid filter type like #{VALID_FILTER_TYPES.sort.to_sentence(last_word_connector: ", or ")} instead of #{filter_type} for column #{db_column_name}"
        end
        DEPRECATED_FIELDS.each do |deprecated_option, replacement|
          next unless options.key?(deprecated_option)

          raise ArgumentError,
            "The #{deprecated_option} option is no longer supported for filters (column #{db_column_name}). Use #{replacement} instead."
        end

        @db_column_name, @filter_type = structure_data(db_column_name, filter_type)
        @filter_with = nil
        set_default_values
        options.each do |key, value|
          send(:"#{key}=", value)
        end
      end

      def structure_data(db_column_name, filter_type)
        filter_type = filter_type.is_a?(Array) ? filter_type[0].to_sym : filter_type.to_sym

        db_column_name = case filter_type
        when :search
          ([] << db_column_name).flatten.map { |x| x.instance_of?(Hash) ? x : x.to_sym }
        else
          db_column_name.is_a?(Array) ? db_column_name[0].to_sym : db_column_name.to_sym
        end
        [db_column_name, filter_type]
      end

      # Set default placeholder for the filter.
      # Date and range filter will not have any placeholder.
      # Else condition is added for fallback.
      def set_default_values
        placeholder = case filter_type
        when :search
          "Search"
        when :string
          "Search #{humanized_field_value(db_column_name)}"
        when :single_select, :multi_select
          "Select/search #{humanized_field_value(db_column_name)}"
        else
          "Enter #{humanized_field_value(db_column_name)}"
        end
        self.placeholder = placeholder
        self.display_name = humanized_field_value(db_column_name).titleize
        self.allow_select_all_option = true
        self.display_if = ->(_arg) { true }
        self.badge_class = {}
      end

      def fetch_config(user = nil)
        FetchConfig.resolve(@fetch_config, user)
      end

      def badge_class=(value)
        badge_classes = value.to_h.stringify_keys.with_indifferent_access
        invalid = badge_classes.values.map(&:to_s) - DslConstants::BADGE_CLASSES
        if invalid.any?
          raise ArgumentError,
            "badge_class must contain only valid badge classes like #{DslConstants::BADGE_CLASSES.sort.to_sentence(last_word_connector: ", or ")}, error in #{value} for filter #{db_column_name}"
        end

        @badge_class = badge_classes
      end

      def badge_class_for(value)
        badge_class[value.to_s].presence&.to_s
      end

      # Methods to filter the records based on the filter type.
      class << self
        def operator_options_for(filter_type)
          default = default_operator_for(filter_type)
          (OPERATORS_BY_FILTER_TYPE[filter_type] || DEFAULT_OPERATORS).map do |key|
            operator_option(key, default)
          end
        end

        def operator_options_map
          OPERATORS_BY_FILTER_TYPE.merge(default: DEFAULT_OPERATORS).map do |filter_type, keys|
            [filter_type, keys.map { |key| operator_option(key, default_operator_for(filter_type)) }]
          end.to_h.with_indifferent_access
        end

        def default_operator_for(filter_type)
          DEFAULT_OPERATOR_BY_FILTER_TYPE[filter_type] || DEFAULT_OPERATORS.first
        end

        def operator_value_mode(operator)
          OPERATOR_VALUE_MODES[operator] || :single
        end

        def filtered_data(filter_params, records, filters)
          filter_params&.each do |scope_type, scope_value|
            filter_method = FILTER_METHOD_TYPES[scope_type]
            records = send(:"ct_#{filter_method}_filter", scope_value, records, filters) if scope_value.present?
          end
          records
        end

        def ct_search_filter(scope_value, records, filters, _condition = nil)
          return records unless scope_value.present? && filters.present?

          table_name = records.table_name
          filter = filters.find { |x| x.filter_type.eql?(:search) }
          return records.send(filter.filter_with, scope_value) if filter.filter_with.present?

          query_variables = []
          filter.db_column_name.each do |col|
            case col
            when Symbol
              query_variables << "#{table_name.pluralize}.#{col}"
            when Hash
              col.map do |key, value|
                value.map { |val| query_variables << "#{key.to_s.pluralize}.#{val}" }
              end
            end
          end
          terms = scope_value.downcase.split(/\s+/)
          terms = terms.map do |e|
            "#{e.tr("*", "%").prepend("%")}%".squeeze("%")
          end
          sql = ""
          query_variables.each.with_index do |column, i|
            sql.concat("#{column}::TEXT ILIKE ?")
            sql.concat(" OR ") unless query_variables.size.eql?(i + 1)
          end

          if filter.db_column_name.map { |x| x.is_a?(Hash) }.include?(true)
            associations_hash = filter.db_column_name.grep(Hash).last
            records = records.left_joins(associations_hash.keys).distinct
          end

          records.where(
            terms.map { |_term| "(#{sql})" }.join(" AND "),
            *terms.map { |e| [e] * query_variables.size }.flatten
          )
        end

        def ct_date_and_range_filter(scope_value, records, filters, condition = nil)
          return records unless scope_value.present? && filters.present?

          filters = filters.select { |filter| %i[date range].include?(filter.filter_type) }

          scope_value.each do |key, value|
            date_range_filters = filters.select { |filter| filter.db_column_name.to_s == key.to_s }

            date_range_filters.each do |filter|
              records = apply_date_and_range_condition(records, filter, key, value, condition)
            end
          end
          records
        end

        def ct_dropdown_filter(scope_value, records, filters, condition = nil)
          return records unless scope_value.present? && filters.present?

          filters = filters.select { |filter| %i[single_select multi_select].include?(filter.filter_type) }

          scope_value.each do |key, value|
            dropdown_filters = filters.select { |filter| filter.db_column_name.to_s == key.to_s }

            dropdown_filters.each do |filter|
              records = apply_dropdown_condition(records, filter, key, value, condition)
            end
          end
          records
        end

        def ct_string_filter(scope_value, records, filters, condition = nil)
          return records unless scope_value.present? && filters.present?

          filters = filters.select { |filter| filter.filter_type.eql?(:string) }

          scope_value.each do |key, value|
            string_filters = filters.select { |filter| filter.db_column_name.to_s == key.to_s }

            string_filters.each do |filter|
              records = apply_string_condition(records, filter, key, value, condition)
            end
          end
          records
        end

        def ct_advanced_filter(params, records, filters)
          return records if params.blank? || filters.blank?

          apply_advanced_conditions(params, records, filters)
        end

        private

        def apply_advanced_conditions(params, records, filters)
          return records if params.blank?

          result = nil

          params.each do |param|
            base = (result.nil? || param[:operator].to_s == "or") ? records : result
            filtered = apply_advanced_condition(param, base, filters)
            next if filtered.nil?

            result = (result.nil? || param[:operator].to_s != "or") ? filtered : result.or(filtered)
          end

          result
        end

        def apply_advanced_condition(param, records, filters)
          return apply_advanced_conditions(param[:value], records, filters) if param[:filter_type].to_s == "group"

          method_name = FILTER_METHOD_TYPES[param[:filter_type]]
          return if method_name.blank?

          scope_value = {param[:filter_name] => param[:value]}
          send(:"ct_#{method_name}_filter", scope_value, records, filters, param[:condition])
        end

        def apply_dropdown_condition(records, filter, key, value, condition)
          return apply_filter_with(records, filter, value, condition) if filter.filter_with.present?

          records.ct_dropdown_filter_condition(column: key, value:, condition:)
        end

        def apply_date_and_range_condition(records, filter, key, value, condition)
          return apply_filter_with(records, filter, value, condition) if filter.filter_with.present?

          records.ct_range_filter_condition(column: key, value:, condition:)
        end

        def apply_string_condition(records, filter, key, value, condition)
          return apply_filter_with(records, filter, value, condition) if filter.filter_with.present?

          records.ct_string_filter_condition(column: key, value:, condition:)
        end

        def apply_filter_with(records, filter, value, condition)
          return records unless value.present? || valueless_condition?(condition)

          if condition.present?
            # Advanced-filter scopes accept the applied operator condition.
            records.send(filter.filter_with, value, condition)
          else
            # filter_with scopes take (value) — date/range values arrive as
            # "from to to" strings the scope splits itself (v8.2.0 contract).
            records.send(filter.filter_with, value)
          end
        end

        def valueless_condition?(condition)
          condition.present? && operator_value_mode(condition) == :none
        end

        def operator_option(key, default_key)
          {key: key, label: key.to_s.humanize, value_mode: operator_value_mode(key), default: key == default_key}
        end
      end
    end
  end
end
