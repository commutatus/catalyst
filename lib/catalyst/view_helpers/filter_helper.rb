module Catalyst
  module ViewHelpers
    module FilterHelper
      def visible_filters(filters)
        filters.select { |f| f.display_if.call(@ar_object) }
      end

      def filter_param_value(filter_type, column_name = nil)
        return if advanced_filters_active? && %i[search advanced].exclude?(filter_type.to_sym)

        if defined?(@applied_filter_params) && @applied_filter_params.present?
          value = if column_name
            @applied_filter_params[filter_type.to_s]&.dig(column_name.to_s)
          else
            @applied_filter_params[filter_type.to_s]
          end
          return value unless value.nil?
        end

        filters = Catalyst::Utils.decode_filter_params(params[:filters])
        filters = filters.to_unsafe_h if filters.respond_to?(:to_unsafe_h)
        filters = (filters || {}).with_indifferent_access

        if column_name
          filters.dig(filter_type, column_name)
        else
          filters[filter_type]
        end
      end

      def filter_options_for(filter, value: nil)
        model_to_use = @associated_model.presence || @model
        is_field_enum = model_to_use&.ar_model&.defined_enums&.key?(filter.db_column_name.to_s)
        state_machine_states = model_to_use.try(:state_machine_states, filter.db_column_name)

        select_options = if filter.fetch_config(::Current.user)
          fetch_filter_selected_options(filter, value)
        elsif filter.helper_method
          send(filter.helper_method)
        elsif state_machine_states
          state_machine_states.map { |state| [state.to_s.titleize, state.to_s] }
        elsif is_field_enum
          model_to_use.ar_model.send(filter.db_column_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
        else
          []
        end

        if filter_empty_option_allowed?(filter) && !select_options.frozen?
          select_options = select_options.dup
          select_options.unshift(["(Empty)", "ct_empty"])
          select_options.uniq!
        end

        return select_options unless filter.allow_select_all_option && filter.filter_type.to_s == "multi_select"

        ([["(Select All)", Catalyst::Models::Filter::SELECT_ALL_VALUE]] + select_options.to_a).uniq
      end

      def filter_option_pair(option, filter = nil)
        label, value, attrs = option.is_a?(Array) ? option : [option, option]
        attrs = attrs.is_a?(Hash) ? attrs.symbolize_keys : {}
        badge_class = attrs[:badge_class].presence || filter&.badge_class_for(value)
        if badge_class
          label = label.to_s.upcase
          attrs = attrs.merge(badge_class:)
        end
        attrs.present? ? [label, value.to_s, attrs] : [label, value.to_s]
      end

      def select_filter_option_pairs(filter, value = filter_param_value(filter.filter_type, filter.db_column_name))
        (@_filter_option_pairs ||= {})[[filter, value]] ||= filter_options_for(filter, value:).map { |option| filter_option_pair(option, filter) }
      end

      def select_filter_selected_pairs(filter, value)
        values = Array(value).map(&:to_s)
        return [] if values.empty?

        select_filter_option_pairs(filter).select { |_text, option_value| values.include?(option_value) }
      end

      def filter_active?(filter)
        return false if advanced_filters_active? && %i[search advanced].exclude?(filter.filter_type)

        filter_param_value(filter.filter_type, filter.db_column_name).present? || filter.active_by_default
      end

      def filter_input_data(filter)
        data = {"filter-target" => "filterInput", :action => "click->filter#openFilter",
                "filter-type" => filter.filter_type, "db-column" => filter.db_column_name}
        case filter.filter_type
        when :single_select, :multi_select
          data["bs-min-width"] = "240"
          data["bs-max-width"] = "400"
          data[:action] += " change->filter#commitSelectFilter" if filter.filter_type == :single_select
          data.merge!(select_filter_fetch_data(filter))
        when :range, :string
          data["bs-toggle"] = "menu"
          data["bs-auto-close"] = "outside"
          data[:action] += " hide.bs.menu->filter#applyOnPopupClose"
        end
        data
      end

      def select_filter_fetch_data(filter)
        fetch_data = filter_fetch_data(filter)
        return {} if fetch_data.blank?

        {:controller => "select", "select-fetch-url-value" => fetch_data[:fetch_url],
         "select-dependent-fields-value" => fetch_data[:dependent_fields]}
      end

      def filter_chip_classes(_filter)
        "filter-chip"
      end

      def select_filter_chip_display_value(filter, value)
        texts = select_filter_selected_pairs(filter, value).map(&:first).presence || Array(value).compact_blank
        return if texts.empty?

        (filter.filter_type == :multi_select) ? filter_chip_display_value(filter, texts) : texts.first.to_s
      end

      def filter_chip_display_value(filter, value)
        return nil unless value.present?

        case filter.filter_type
        when :multi_select
          text = value[0].to_s
          text += " + #{value.size - 1}" if value.size > 1
          text
        when :date
          value.split(" to ").map { |date| Date.parse(date).strftime(Catalyst.config.display_date_format) }.uniq.join(" to ")
        else
          value.to_s
        end
      end

      def filter_chip_remove_classes(value)
        "filter-chip-remove #{"hidden" unless value.present?}"
      end

      def filters_applied?
        @applied_filter_params.present? || params[:filters].present?
      end

      def filter_fetch_data(filter)
        config = filter.fetch_config(::Current.user)
        return {} unless config

        {
          fetch_url: catalyst.fetch_options_path(config: config.signed_payload),
          dependent_fields: config.dependent_fields.index_with { |field| field }
        }
      end

      private

      def fetch_filter_selected_options(filter, value)
        fetch_config = filter.fetch_config(::Current.user)
        pairs = fetch_config.selected_option_pairs(value)
        return pairs if pairs

        return [] if filter.helper_method.blank?

        send(filter.helper_method)
      end

      def filter_empty_option_allowed?(filter)
        return filter.allow_empty_option unless filter.allow_empty_option.nil?
        return false if filter.filter_with.present?

        true
      end
    end
  end
end
