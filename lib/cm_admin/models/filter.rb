require_relative 'utils/helpers'

module CmAdmin
  module Models
    class Filter
      include Utils::Helpers

      attr_accessor :db_column_name, :filter_type, :placeholder, :collection, :filter_with, :helper_method,
                    :display_name, :active_by_default, :allow_empty_option, :display_if, :default_value

      VALID_FILTER_TYPES = Set[:date, :multi_select, :range, :search, :single_select].freeze
      DEFAULT_SEARCH_FILTER_COLUMNS = %i[formatted_id id email name].freeze
      FILTER_METHOD_TYPES = {
        date: 'date_and_range',
        range: 'date_and_range',
        single_select: 'dropdown',
        multi_select: 'dropdown',
        advanced: 'advanced',
        search: 'search'
      }.with_indifferent_access.freeze

      def initialize(db_column_name:, filter_type:, options: {})
        if db_column_name.is_a?(Array) && db_column_name.size > 1 && !filter_type.to_sym.eql?(:search)
          raise TypeError,
                "Can't have array of multiple columns for #{filter_type} filter"
        end
        unless VALID_FILTER_TYPES.include?(filter_type.to_sym)
          raise ArgumentError,
                "Kindly select a valid filter type like #{VALID_FILTER_TYPES.sort.to_sentence(last_word_connector: ', or ')} instead of #{filter_type} for column #{db_column_name}"
        end

        @db_column_name, @filter_type = structure_data(db_column_name, filter_type)
        @filter_with = nil
        set_default_values
        options.each do |key, value|
          send("#{key}=", value)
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
                        'Search'
                      when :single_select, :multi_select
                        "Select/search #{humanized_field_value(db_column_name)}"
                      else
                        "Enter #{humanized_field_value(db_column_name)}"
                      end
        self.placeholder = placeholder
        self.display_name = humanized_field_value(db_column_name).titleize
        self.display_if = ->(_arg) { true }
      end

      # Methods to filter the records based on the filter type.
      class << self
        def filtered_data(filter_params, records, filters)
          filter_params&.each do |scope_type, scope_value|
            filter_method = FILTER_METHOD_TYPES[scope_type]
            records = send("cm_#{filter_method}_filter", scope_value, records, filters) if scope_value.present?
          end
          records
        end

        def cm_search_filter(scope_value, records, filters)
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
            "#{e.gsub('*', '%').prepend('%')}%".gsub(/%+/, '%')
          end
          sql = ''
          query_variables.each.with_index do |column, i|
            sql.concat("#{column}::TEXT ILIKE ?")
            sql.concat(' OR ') unless query_variables.size.eql?(i + 1)
          end

          if filter.db_column_name.map { |x| x.is_a?(Hash) }.include?(true)
            associations_hash = filter.db_column_name.select { |x| x if x.is_a?(Hash) }.last
            records = records.left_joins(associations_hash.keys).distinct
          end

          records.where(
            terms.map { |_term| sql }.join(' AND '),
            *terms.map { |e| [e] * query_variables.size }.flatten
          )
        end

        def cm_date_and_range_filter(scope_value, records, filters)
          return records unless scope_value.present? && filters.present?

          scope_value.each do |key, value|
            filters.select { |x| x if %i[date range].include?(x.filter_type) && x.db_column_name.to_s == key.to_s }.each do |filter|
              next unless value.present?

              value = value.split(' to ')
              from = value[0].presence
              to = value[1].presence
              records = if filter.filter_with.present?
                          records.send(filter.filter_with, from, to)
                        else
                          records.where(key => from..to)
                        end
            end
          end
          records
        end

        def cm_dropdown_filter(scope_value, records, filters)
          return records unless scope_value.present? && filters.present?

          scope_value.each do |key, value|
            value = value.map { |x| x == 'cm_empty' ? nil : x } if value.is_a?(Array) && value.include?('cm_empty')
            filters.select { |x| x if %i[single_select multi_select].include?(x.filter_type) && x.db_column_name.to_s == key.to_s }.each do |filter|
              if filter.filter_with.present?
                records = records.send(filter.filter_with, value) if value.present?
              elsif value == 'cm_empty'
                records = records.where(key => nil)
              elsif value.present?
                records = records.where(key => value)
              end
            end
          end
          records
        end

        def cm_advanced_filter(params, records, filters)
          # return records if params.blank? || filters.blank?

          # first_condition_applied = false

          # params.each do |param|
          #   filter = filters.find { |f| f.db_column_name.to_s == param[:filter_name].to_s }
          #   next unless filter.present?

          #   filter_scope_value = { filter.db_column_name.to_s => param[:value] }
          #   filter_method = FILTER_METHOD_TYPES[filter.filter_type]
          #   filtered_records = send("cm_#{filter_method}_filter", filter_scope_value, records, filters)
          #   unless first_condition_applied
          #     records = filtered_records
          #     first_condition_applied = true
          #   end

          #   records = if param[:operator] == 'or'
          #               records.or(filtered_records)
          #             else
          #               filtered_records
          #             end
          # end
          records.distinct
        end
      end
    end
  end
end
