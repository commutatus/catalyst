module CmAdmin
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

        filters = CmAdmin::Utils.decode_filter_params(params[:filters])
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

        select_options = if filter.fetch_config
          fetch_filter_selected_options(filter, value)
        elsif filter.helper_method
          send(filter.helper_method)
        elsif filter.collection
          filter.collection
        elsif is_field_enum
          model_to_use.ar_model.send(filter.db_column_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
        else
          []
        end

        if filter_empty_option_allowed?(filter) && !select_options.frozen?
          select_options = select_options.dup
          select_options.unshift(["(Empty)", "cm_empty"])
          select_options.uniq!
        end

        return select_options unless filter.allow_select_all_option && filter.filter_type.to_s == "multi_select"

        ([["(Select All)", CmAdmin::Models::Filter::SELECT_ALL_VALUE]] + select_options.to_a).uniq
      end

      def filter_option_pair(option)
        if option.is_a?(Array)
          [option[0], option[1].to_s]
        else
          [option, option.to_s]
        end
      end

      def select_filter_option_pairs(filter)
        (@_filter_option_pairs ||= {})[filter] ||= filter_options_for(
          filter, value: filter_param_value(filter.filter_type, filter.db_column_name)
        ).map { |option| filter_option_pair(option) }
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

      def filter_selected_display_text(value, options)
        return value unless value.present? && options.first.is_a?(Array)

        options.filter_map { |collection| collection[0] if collection[1].to_s.eql?(value) }.join(", ")
      end

      def filter_selected_display_texts(value, options)
        return value unless value.present? && options[0].is_a?(Array)

        options.each_with_object([]) do |array, result|
          result << array[0] if value.include?(array[1].to_s)
        end
      end

      def filter_input_data(filter)
        data = {"filter-target" => "filterInput", :action => "click->filter#openFilter",
                "filter-type" => filter.filter_type, "db-column" => filter.db_column_name}
        case filter.filter_type
        when :single_select, :multi_select
          data["bs-min-width"] = "240"
          data[:action] += " change->filter#commitSelectFilter" if filter.filter_type == :single_select
          if filter.fetch_config
            fetch_data = filter_fetch_data(filter)
            data[:controller] = "select"
            data["select-fetch-url-value"] = fetch_data[:fetch_url]
            data["select-dependent-fields-value"] = fetch_data[:dependent_fields]
          end
        when :range, :string
          data["bs-toggle"] = "menu"
          data["bs-auto-close"] = "outside"
          data[:action] += " hide.bs.menu->filter#applyOnPopupClose"
        end
        data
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
          dates = value.split(" to ")
          start_date = Date.parse(dates[0])
          end_date = dates[1].present? ? Date.parse(dates[1]) : nil
          "#{start_date.strftime("%b %-d, %Y")} to #{end_date&.strftime("%b %-d, %Y")}"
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
        config = filter.fetch_config
        return {} unless config

        config_hash = Rails.application.message_verifier(:cm_admin_fetch_config).generate(config)
        {
          fetch_url: cm_admin.fetch_options_path(config: config_hash),
          dependent_fields: config[:dependent_fields].index_with { |field| field }
        }
      end

      private

      def fetch_filter_selected_options(filter, value)
        return [] if value.blank?

        config = filter.fetch_config
        model = config[:model].constantize
        unless model.column_names.include?(config[:value])
          return filter.collection.presence || [] if filter.helper_method.blank?

          return send(filter.helper_method)
        end

        model.where(config[:value] => value).map do |record|
          [record.public_send(config[:title]), record.public_send(config[:value])]
        end
      end

      def filter_empty_option_allowed?(filter)
        return filter.allow_empty_option unless filter.allow_empty_option.nil?
        return false if filter.filter_with.present?

        true
      end
    end
  end
end
