module CmAdmin
  module ViewHelpers
    module SortHelper
      def visible_sorts(sort_entity:, ar_object:)
        sort_entity.sort_columns.select { |sort| sort.visible?(ar_object) }
      end

      def active_sorts(ar_object:, sort_params:, sort_entity:)
        available_sorts = visible_sorts(sort_entity: sort_entity, ar_object: ar_object)

        if sort_params.present?
          applied_sorts = sort_params.to_h.filter_map do |column_name, sort_params_for_column|
            sort = available_sorts.find { |candidate| candidate.column == column_name }
            next unless sort && sort_params_for_column.respond_to?(:key?)

            { column: column_name, direction: sort_params_for_column[:dir], datatype: sort_params_for_column[:type],
              display_name: sort.display_name }
          end
          return applied_sorts if applied_sorts.present?
        end

        default_sorts = available_sorts.select(&:configured_as_default?)
        default_sorts = [available_sorts.first] if default_sorts.blank?

        default_sorts.compact.map do |sort|
          {
            column: sort.column,
            direction: sort.default_direction || CmAdmin::Models::Sort::DEFAULT_DIRECTION,
            datatype: sort.datatype,
            display_name: sort.display_name
          }
        end
      end

      def sort_direction_options
        [%w[Ascending asc], %w[Descending desc]]
      end

      def sort_column_options(available_sorts:)
        options = available_sorts.map do |sort|
          [sort.display_name, sort.column, { data: { sort_datatype: sort.datatype,
                                                     display_name: sort.display_name } }]
        end
        [['Select Column', '']] + options
      end

      def sort_column_options_for_row(available_sorts:, active_sorts:, selected_column:)
        other_active_sorts = active_sorts.reject { |sort| sort[:column] == selected_column }
        available_sorts = available_sorts.reject do |sort|
          other_active_sorts.any? { |active_sort| active_sort[:column] == sort.column }
        end
        sort_column_options(available_sorts:)
      end

      def new_sort_column_options(available_sorts:, active_sorts: [])
        available_sorts = available_sorts.reject do |sort|
          active_sorts.any? { |active_sort| active_sort[:column] == sort.column }
        end
        sort_column_options(available_sorts:)
      end
    end
  end
end
