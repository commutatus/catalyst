module CmAdmin
  module ViewHelpers
    module AdvancedFilterHelper
      DEFAULT_OPERATOR = 'and'.freeze

      def advanced_filters_active?
        return @applied_filter_params[:advanced].present? if defined?(@applied_filter_params) && @applied_filter_params.present?

        raw_filter_params[:advanced].present?
      end

      def advanced_filter_conditions
        conditions = filter_param_value(:advanced)
        return [] unless conditions.is_a?(Array)

        conditions.filter_map do |condition|
          condition = condition.to_unsafe_h if condition.respond_to?(:to_unsafe_h)
          condition if condition.is_a?(Hash)
        end
      end

      def advanced_filter_conjunction_options
        [%w[And and], %w[Or or]]
      end

      def advanced_filter_operator(condition)
        condition&.dig('operator') || DEFAULT_OPERATOR
      end

      def advanced_filter_operator_options(filter)
        CmAdmin::Models::Filter.operator_options_for(filter&.filter_type).map do |config|
          [config[:label], config[:key].to_s, { 'data-value-mode' => config[:value_mode] }]
        end
      end

      def advanced_filter_operators_json
        CmAdmin::Models::Filter.operator_options_map.to_json
      end

      def advanced_filter_dropdown_data(filter, value)
        selected_values = Array(value).map(&:to_s)
        options = filter_options_for(filter).map do |option|
          text, option_value = filter_option_pair(option)
          { text: text, value: option_value.to_s, selected: selected_values.include?(option_value.to_s) }
        end
        selected_options = options.select { |option| option[:selected] }
        multi = filter.filter_type == :multi_select

        {
          multi: multi,
          options: options,
          selected_texts: selected_options.pluck(:text),
          input_value: multi ? selected_options.pluck(:value).join(',') : selected_options.dig(0, :value)
        }
      end

      private

      def raw_filter_params
        decoded = CmAdmin::Utils.decode_filter_params(params[:filters])
        decoded = decoded.to_unsafe_h if decoded.respond_to?(:to_unsafe_h)
        (decoded || {}).with_indifferent_access
      end
    end
  end
end
