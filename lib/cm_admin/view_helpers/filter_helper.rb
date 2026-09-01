module CmAdmin
  module ViewHelpers
    module FilterHelper
      def generate_filters(filters)
        return '' if filters.blank?

        visible_filters = filters.select { |f| f.display_if.call(@ar_object) }
        search_filter = visible_filters.find { |x| x.filter_type.eql?(:search) }
        other_filters = visible_filters.reject { |x| x.filter_type.eql?(:search) }
        concat(content_tag(:div, class: 'cm-filters-v2') do
          concat(content_tag(:div, class: 'cm-filters-v2__inner') do
            concat add_search_filter(search_filter) if search_filter
            if other_filters.any?
              concat filter_ui(other_filters)
              concat add_filters_dropdown(other_filters)
            end
            concat clear_filters
          end)
        end)
        nil
      end

      def add_filters_dropdown(filters)
        concat(content_tag(:button, class: 'dropdown btn-ghost', data: { bs_toggle: 'dropdown' }) do
          concat tag.i(class: 'fas fa-filter')
          concat tag.span 'Filters'
        end)

        concat(content_tag(:div, class: 'dropdown-menu dropdown-popup') do
          concat(content_tag(:div, class: 'popup-base') do
            concat(content_tag(:div, class: 'popup-inner') do
              concat(content_tag(:div, class: 'search-area') do
                concat tag.input placeholder: 'Search', data: { behaviour: 'dropdown-filter-search' }
              end)
              concat(content_tag(:div, class: 'list-area') do
                filters.each do |filter|
                  concat(content_tag(:div, class: 'pointer list-item', data: { behaviour: 'filter-option',
                                                                               filter_type: filter.filter_type,
                                                                               db_column: filter.db_column_name }) do
                           tag.span filter.display_name.to_s
                         end)
                end
              end)
            end)
          end)
        end)
        nil
      end

      def clear_filters
        has_filters = @applied_filter_params.present? || params[:filters].present?
        concat(content_tag(:div, class: "clear-btn #{has_filters ? '' : 'hidden'}") do
          tag.span 'Clear all'
        end)
        nil
      end

      def filter_ui(filters)
        filters.each do |filter|
          case filter.filter_type
          when :date
            concat add_date_filter(filter)
          when :range
            concat add_range_filter(filter)
          when :single_select
            concat add_single_select_filter(filter)
          when :multi_select
            concat add_multi_select_filter(filter)
          end
        end
        nil
      end

      def filter_chip(value, filter)
        data_hash = { behaviour: 'filter-input', filter_type: filter.filter_type, db_column: filter.db_column_name }
        data_hash.merge!(bs_toggle: 'dropdown', bs_auto_close: 'outside') if %w[single_select multi_select range].include?(filter.filter_type.to_s)

        if value && filter.filter_type.to_s.eql?('multi_select')
          truncated_value = value[0]
          truncated_value += " + #{value.size - 1}" if value.size > 1
        end

        if value && filter.filter_type.to_s.eql?('date')
          return unless value.present?

          value = value.split(' to ')
          start_date = Date.parse(value[0])
          end_date = value[1].present? ? Date.parse(value[1]) : nil
          truncated_value = "#{start_date.strftime('%b %-d, %Y')} to #{end_date&.strftime('%b %-d, %Y')}"
        end

        concat(content_tag(:div, class: "filter-chip #{filter.filter_type.to_s.eql?('single_select') ? 'dropdown' : ''}", data: data_hash) do
          concat tag.span "#{filter.display_name} ", class: 'filter-name'
          concat tag.span (filter.filter_type.to_s.in?(%w[multi_select date]) ? truncated_value : value).to_s
          concat(content_tag(:div, class: "filter-chip-remove #{value ? '' : 'hidden'}") do
            tag.i class: 'fa fa-times bolder'
          end)
        end)
        nil
      end

      def add_search_filter(filter)
        tag.div class: 'filter-search' do
          concat(content_tag(:div, class: 'input-group input-group-sm') do
            concat(content_tag(:span, class: 'input-group-text') do
              tag.i class: 'fa fa-search'
            end)
            concat tag.input type: 'string', class: 'form-control', value: filter_param_value(:search).to_s,
                             placeholder: filter.placeholder, data: { behaviour: 'input-search' }
          end)
        end
      end

      def add_range_filter(filter)
        value = filter_param_value(:range, filter.db_column_name)
        is_active = value || filter.active_by_default
        concat(content_tag(:div, class: "position-relative #{is_active ? '' : 'hidden'}") do
          concat filter_chip(value, filter)

          concat(content_tag(:div, class: 'dropdown-menu dropdown-popup') do
            concat(content_tag(:div, class: 'popup-base') do
              concat(content_tag(:div, class: 'popup-inner') do
                concat(content_tag(:div, class: 'range-container') do
                  from_value = value ? value.split(' to ')[0] : ''
                  concat tag.input type: 'number', min: '0', step: '1', class: 'range-item', value: from_value,
                                   placeholder: 'From', data: { behaviour: 'filter', filter_type: filter.filter_type,
                                                                db_column: filter.db_column_name }
                  to_value = value ? value.split(' to ')[1] : ''
                  concat tag.input type: 'number', min: '0', step: '1', class: 'range-item', value: to_value,
                                   placeholder: 'To', data: { behaviour: 'filter', filter_type: filter.filter_type,
                                                              db_column: filter.db_column_name }
                end)
              end)
            end)
          end)
        end)
        nil
      end

      def add_date_filter(filter)
        value = filter_param_value(:date, filter.db_column_name)
        is_active = value || filter.active_by_default
        concat(content_tag(:div, class: "position-relative #{is_active ? '' : 'hidden'}") do
          concat filter_chip(value, filter)

          concat(content_tag(:div, class: 'date-filter-wrapper w-100') do
            concat tag.input class: 'w-100 pb-1', value: value || '',
                             data: { behaviour: 'filter', filter_type: filter.filter_type, db_column: filter.db_column_name }
          end)
        end)
        nil
      end

      def empty_option_allowed?(filter)
        if filter.allow_empty_option.present?
          filter.allow_empty_option
        elsif filter.filter_with.present?
          false
        else
          true
        end
      end

      def add_single_select_filter(filter)
        value = filter_param_value(filter.filter_type, filter.db_column_name)
        is_active = value || filter.active_by_default

        if filter.lazy_load
          filter_data = { controller: 'lazy-filter', lazy_load: true, db_column: filter.db_column_name,
                          lazy_filter_url_value: lazy_filter_options_url, lazy_filter_filter_value_value: value,
                          lazy_filter_db_column_value: filter.db_column_name }
          concat(content_tag(:div, class: "position-relative #{is_active ? '' : 'hidden'}", data: filter_data) do
            concat filter_chip(value, filter)

            concat(content_tag(:div, class: 'dropdown-menu dropdown-popup') do
              concat(content_tag(:div, class: 'popup-base') do
                concat(content_tag(:div, class: 'popup-inner') do
                  concat(content_tag(:div, class: 'search-area') do
                    concat tag.input placeholder: "Search", data: { behaviour: 'dropdown-filter-search' }
                  end)
                  concat(content_tag(:div, class: 'list-area', data: { behaviour: 'lazy-filter-list' }) do
                    concat(content_tag(:div, class: 'lazy-filter-loading') do
                      concat content_tag(:span, '', class: 'lazy-filter-loading-bar')
                      concat content_tag(:span, '', class: 'lazy-filter-loading-bar')
                      concat content_tag(:span, '', class: 'lazy-filter-loading-bar')
                    end)
                  end)
                end)
              end)
            end)
          end)
        else
          select_options = get_select_filter_options(filter)

          concat(content_tag(:div, class: "position-relative #{is_active ? '' : 'hidden'}") do
            selected_value_text = if value && select_options.first.instance_of?(Array) && select_options.second.instance_of?(Array)
                                    select_options.map { |collection| collection[0] if collection[1].to_s.eql?(value) }.compact.join(', ')
                                  else
                                    value
                                  end
            concat filter_chip(selected_value_text, filter)

            concat(content_tag(:div, class: 'dropdown-menu dropdown-popup') do
              concat(content_tag(:div, class: 'popup-base') do
                concat(content_tag(:div, class: 'popup-inner') do
                  concat(content_tag(:div, class: 'search-area') do
                    concat tag.input placeholder: "Search", data: { behaviour: 'dropdown-filter-search' }
                  end)
                  concat(content_tag(:div, class: 'list-area') do
                    select_options.each do |val|
                      if val.instance_of?(Array)
                        filter_value = val[1]
                        filter_text = val[0]
                      elsif val.instance_of?(String)
                        filter_value = filter_text = val
                      end
                      concat(content_tag(:div, class: "pointer list-item #{value.present? && value.eql?(filter_value.to_s) ? 'selected' : ''}",
                                               data: { behaviour: 'select-option', filter_type: filter.filter_type,
                                                       db_column: filter.db_column_name, value: filter_value }) do
                               concat tag.span filter_text.to_s
                             end)
                    end
                  end)
                end)
              end)
            end)
          end)
        end
        nil
      end

      def add_multi_select_filter(filter)
        value = filter_param_value(filter.filter_type, filter.db_column_name)
        is_active = value || filter.active_by_default

        if filter.lazy_load
          value_mapped_text = value
          filter_data = { controller: 'lazy-filter', behaviour: 'multi-select-filter-wrapper', lazy_load: true,
                          db_column: filter.db_column_name, lazy_filter_url_value: lazy_filter_options_url,
                          lazy_filter_db_column_value: filter.db_column_name }
          concat(content_tag(:div, class: "position-relative #{is_active ? '' : 'hidden'}", data: filter_data) do
            concat filter_chip(value_mapped_text, filter)

            concat(content_tag(:div, class: 'dropdown-menu dropdown-popup', data: { behaviour: 'multi-select-filter-dropdown' }) do
              concat(content_tag(:div, class: 'popup-base') do
                concat(content_tag(:div, class: 'popup-inner') do
                  concat(content_tag(:div, class: 'chips-area', data: { behaviour: 'multi-select-filter-chips-area' }) do
                    if value_mapped_text
                      value_mapped_text.each do |val|
                        concat(content_tag(:div, class: 'chip', data: { value: val }) do
                          concat tag.span val
                          concat(content_tag(:span, data: { behaviour: 'selected-chip' }) do
                            tag.i class: 'fa fa-times'
                          end)
                        end)
                      end
                    end
                  end)
                  concat(content_tag(:div, class: 'search-area') do
                    concat tag.input placeholder: "Search", data: { behaviour: 'dropdown-filter-search' }
                  end)
                  concat(content_tag(:div, class: 'list-area', data: { behaviour: 'lazy-filter-list' }) do
                    concat(content_tag(:div, class: 'lazy-filter-loading') do
                      concat content_tag(:span, '', class: 'lazy-filter-loading-bar')
                      concat content_tag(:span, '', class: 'lazy-filter-loading-bar')
                      concat content_tag(:span, '', class: 'lazy-filter-loading-bar')
                    end)
                  end)
                  concat(content_tag(:div, class: 'popup-footer') do
                    concat tag.button 'Clear', class: 'btn-ghost', data: { behaviour: 'multi-select-filter-clear' }
                    concat tag.button 'Apply', class: 'btn-primary', data: { behaviour: 'multi-select-filter-apply' }
                  end)
                end)
              end)
            end)
          end)
        else
          select_options = get_select_filter_options(filter)

          if value && select_options[0].instance_of?(Array)
            value_mapped_text = []
            select_options.each do |array|
              value_mapped_text << array[0] if value.include?(array[1].to_s)
            end
          else
            value_mapped_text = value
          end

          concat(content_tag(:div, class: "position-relative #{is_active ? '' : 'hidden'}", data: { behaviour: 'multi-select-filter-wrapper' }) do
            concat filter_chip(value_mapped_text, filter)

            concat(content_tag(:div, class: 'dropdown-menu dropdown-popup', data: { behaviour: 'multi-select-filter-dropdown' }) do
              concat(content_tag(:div, class: 'popup-base') do
                concat(content_tag(:div, class: 'popup-inner') do
                  concat(content_tag(:div, class: 'chips-area', data: { behaviour: 'multi-select-filter-chips-area' }) do
                    if value_mapped_text
                      value_mapped_text.each do |val|
                        concat(content_tag(:div, class: 'chip') do
                          concat tag.span val
                          concat(content_tag(:span, data: { behaviour: 'selected-chip' }) do
                            tag.i class: 'fa fa-times'
                          end)
                        end)
                      end
                    end
                  end)
                  concat(content_tag(:div, class: 'search-area') do
                    concat tag.input placeholder: "Search", data: { behaviour: 'dropdown-filter-search' }
                  end)
                  concat(content_tag(:div, class: 'list-area') do
                    select_options.each do |val|
                      if val.instance_of?(Array)
                        filter_value = val[1]
                        filter_text = val[0]
                      elsif val.instance_of?(String)
                        filter_value = filter_text = val
                      end
                      concat(content_tag(:div, class: "list-item pointer", data: { behaviour: 'select-option',
                                                                                   filter_type: filter.filter_type,
                                                                                   db_column: filter.db_column_name,
                                                                                   value: filter_value }) do
                               concat tag.input class: 'form-check-input m-0 pointer', type: 'checkbox',
                                                checked: value ? value.include?(filter_value.to_s) : false,
                                                data: { behaviour: 'multi-select-filter-checkbox', value: filter_value }
                               concat tag.label filter_text.to_s, class: 'form-check-label pointer'
                             end)
                    end
                  end)
                  concat(content_tag(:div, class: 'popup-footer') do
                    concat tag.button 'Clear', class: 'btn-ghost', data: { behaviour: 'multi-select-filter-clear' }
                    concat tag.button 'Apply', class: 'btn-primary', data: { behaviour: 'multi-select-filter-apply' }
                  end)
                end)
              end)
            end)
          end)
        end
        nil
      end

      def lazy_filter_options_url
        model_for_route = @associated_model.presence || @model
        return '' unless model_for_route

        cm_admin.send("cm_filter_options_#{model_for_route.name.underscore}_path")
      rescue StandardError
        ''
      end

      def get_select_filter_options(filter)
        model_to_use = @associated_model.presence || @model
        is_field_enum = model_to_use&.ar_model&.defined_enums&.keys&.include?(filter.db_column_name.to_s)

        select_options = if filter.helper_method
                           send(filter.helper_method)
                         elsif filter.collection
                           filter.collection
                         elsif is_field_enum
                           model_to_use.ar_model.send(filter.db_column_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
                         else
                           []
                         end

        if empty_option_allowed?(filter) && !select_options.frozen?
          select_options.unshift(['(Empty)', 'cm_empty'])
          select_options.uniq!
        end

        select_options
      end

      private

      def filter_param_value(filter_type, column_name = nil)
        if defined?(@applied_filter_params) && @applied_filter_params.present?
          value = if column_name
                    @applied_filter_params[filter_type.to_s]&.dig(column_name.to_s) || @applied_filter_params[filter_type.to_sym]&.dig(column_name.to_sym)
                  else
                    @applied_filter_params[filter_type.to_s] || @applied_filter_params[filter_type.to_sym]
                  end
          return value unless value.nil?
        end
        if column_name
          params.dig(:filters, filter_type, :"#{column_name}") || params.dig(:filters, filter_type.to_s, column_name.to_s)
        else
          params.dig(:filters, filter_type) || params.dig(:filters, filter_type.to_s)
        end
      end
    end
  end
end
