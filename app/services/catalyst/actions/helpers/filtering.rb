module Catalyst
  module Actions
    module Helpers
      module Filtering
        KEYNAV_TIME_PRECISION = lambda do |attributes|
          attributes.each { |name, value| attributes[name] = value.utc.strftime("%F %T.%6N UTC") if value.respond_to?(:utc) }
        end

        def apply_scopes(records, scoped_action = current_action)
          Catalyst::Authorization.apply_model_scopes(records, model, scoped_action)
        end

        def load_dashboard_records
          records = model.ar_model
          records = apply_scopes(records) if current_action.scopes.present?
          if current_action.filters.present?
            records = Catalyst::Models::Filter.filtered_data(model.filter_params(params, action: current_action), records, current_action.filters)
          end
          records
        end

        def filter_by(params, records, parent_record: nil, filter_params: {}, _sort_params: {}, filter_definition_list: nil, keynav: false)
          filtered_result = OpenStruct.new
          ct_model = associated_model || model
          context_object = ar_object || ct_model.ar_model.new
          sort_params = params[:sort]&.permit!&.to_h
          if records.nil?
            records = Catalyst::Authorization.policy_scope(model.name, current_action.name)
          end
          keynav &&= Catalyst.config.keynav_pagination && records.order_values.empty?
          records = Catalyst::Models::Sort.apply_sorts(ct_model:, records:, sort_params:, ar_object: context_object)
          filter_definition_list ||= filter_definitions
          final_data = Catalyst::Models::Filter.filtered_data(filter_params, records, filter_definition_list)
          estimated_count = estimated_pagination_count(final_data)
          limit = controller.instance_variable_get(:@records_per_page)
          keyset = Catalyst::Models::Sort.keyset_order(ct_model:, sort_params:, ar_object: context_object) if keynav && keyset_compatible?(final_data)
          pagy, records = if keyset
            keynav_paginate(final_data, keyset, limit:, estimated_count:)
          else
            pagy_vars = estimated_count ? {count: estimated_count, estimated_count: true} : {}
            pagy(:offset, final_data, limit:, **pagy_vars)
          end
          filtered_result.data = records
          filtered_result.pagy = pagy
          filtered_result.parent_record = parent_record
          filtered_result.associated_model = associated_model.name if associated_model
          filtered_result
        end

        def keyset_compatible?(records)
          records.group_values.empty? && records.joins_values.empty? && records.left_outer_joins_values.empty? &&
            records.select_values.empty? && !records.distinct_value
        end

        def keynav_paginate(records, keyset, limit:, estimated_count:)
          pagy, page_records = pagy(:keynav_js, records.reorder(keyset), keyset:, limit:, pre_serialize: KEYNAV_TIME_PRECISION, estimated_count: estimated_count.present?)
          pagy.extend(Catalyst::KeynavTotals).total_count = estimated_count || records.reorder(nil).count
          [pagy, page_records]
        end

        def estimated_pagination_count(records)
          threshold = Catalyst.config.count_threshold
          return nil if threshold.blank?

          estimate = records.fast_count
          return nil if estimate.nil? || estimate < threshold

          estimate
        end

        def kanban_filter_by(params, records, filter_params = {}, _sort_params = {}, is_turbo_stream: false)
          filtered_result = OpenStruct.new
          ct_model = associated_model || model
          context_object = ar_object || ct_model.ar_model.new
          sort_params = params[:sort]&.permit!&.to_h

          records = Catalyst::Authorization.policy_scope(model.name, :index) if records.nil?
          records = Catalyst::Models::Filter.filtered_data(filter_params, records, filter_definitions)
          final_data_without_sort = records
          final_data = Catalyst::Models::Sort.apply_sorts(ct_model:, records:, sort_params:, ar_object: context_object)

          filtered_result.data = {}
          filtered_result.paging = {}
          filtered_result.paging["next_page"] = true

          group_column = model.kanban_enum_column(current_action)
          filtered_result.group_column = group_column
          group_record_count = final_data_without_sort.group(group_column.to_sym).count

          per_page = kanban_per_page
          page = [params[:page].to_i, 1].max
          max_page = (group_record_count.reject { |k, _v| k.nil? }.values.max.to_i / per_page.to_f).ceil
          filtered_result.paging["next_page"] = (page.to_i < max_page)
          filtered_result.column_count = group_record_count.reject { |key, _value| key.blank? }

          column_names = model.ar_model.defined_enums.fetch(group_column).keys
          if current_action.kanban_attr[:only].present?
            column_names &= current_action.kanban_attr[:only]
          elsif current_action.kanban_attr[:exclude].present?
            column_names -= current_action.kanban_attr[:exclude]
          end
          column_names.each do |column|
            total_count = group_record_count[column]
            filtered_result.data[column] = ""
            next if page.to_i > (total_count.to_i / per_page.to_f).ceil

            _, records = pagy(:offset, final_data.where(group_column => column), limit: per_page, page:)
            filtered_result.data[column] = if is_turbo_stream
              records
            else
              controller.send(:render_to_string, partial: "catalyst/main/kanban_card",
                locals: {ar_collection: records, column_name: column})
            end
          end
          filtered_result
        end

        KANBAN_PER_PAGE = 20
        KANBAN_MAX_PER_PAGE = 100

        # Cards loaded per column. Capped so one request can't render every card of every column.
        def kanban_per_page
          per_page = params[:per_page].to_i
          per_page.positive? ? [per_page, KANBAN_MAX_PER_PAGE].min : KANBAN_PER_PAGE
        end

        def calendar_filter_by(params, records, filter_params = {})
          month = Catalyst::Models::CalendarMonth.new(params[:month])

          records = Catalyst::Models::Filter.filtered_data(filter_params, records, filter_definitions)
          records = records_on_dates(records, month.visible_range)
          sort_params = params[:sort]&.permit!&.to_h
          records = Catalyst::Models::Sort.apply_sorts(ct_model: model, records:, sort_params:,
            ar_object: ar_object || model.ar_model.new)
          # The title and colour can read associations (e.g. user_full_name), so load them for all records at once.
          # One record past the cap is fetched so the calendar can tell the list was cut short.
          records = records.order(current_action.calendar_attr[:date_field])
            .preload_associations_lazily.limit(Catalyst::UI::Calendar::Component::MAX_EVENTS + 1)

          OpenStruct.new(data: records, month:)
        end

        # Records whose calendar dates overlap the range, including ones that start before it and end inside it.
        def records_on_dates(records, range)
          calendar = current_action.calendar_attr
          end_field = calendar[:end_field] || calendar[:date_field]
          records.where(calendar[:date_field] => ..range.last.end_of_day).where(end_field => range.first.beginning_of_day..)
        end

        def filter_definitions
          if associated_model.present?
            associated_index_action = Catalyst::Models::Action.find_by(associated_model, name: "index")
            associated_index_action&.filters || []
          else
            current_action&.filters || []
          end
        end

        def setup_filtered_records(params, records)
          records = prepare_records_with_scopes(records)
          filter_model, filter_action = setup_filter_configuration
          assign_instance_variable(:@applied_filter_params, filter_model.filter_params(params, action: filter_action))
          return handle_filter_redirect if should_redirect_with_filters?(params)

          filter_by(params, records, filter_params: applied_filter_params)
        end

        def prepare_records_with_scopes(records)
          records = apply_scopes(records)
          records = records.lazy_preload(*current_action.eager_load_associations) if current_action.eager_load_associations.present?
          records
        end

        def setup_filter_configuration
          return [model, current_action] unless ctrl_action.tab_action?

          setup_associated_model_filters || [model, current_action]
        end

        def setup_associated_model_filters
          return unless current_action.associated_model_name.present?

          assign_instance_variable(:@associated_model, Catalyst::Model.find_by(name: current_action.associated_model_name))
          return unless associated_model

          filter_action = determine_filter_action_for_associated_model
          assign_instance_variable(:@filters, filter_action.filters)
          [associated_model, filter_action]
        end

        def determine_filter_action_for_associated_model
          associated_index_action = Catalyst::Models::Action.find_by(associated_model, name: "index")
          if associated_index_action&.filters.present?
            associated_index_action
          elsif current_action.filters.present?
            current_action
          else
            associated_index_action || current_action
          end
        end

        def should_redirect_with_filters?(params)
          applied_filter_params.present? &&
            params[:filters].blank? &&
            params[:clear_filters].blank? &&
            !request.xhr?
        end

        def handle_filter_redirect
          @pending_redirect = "#{request.path}?#{{filters: Catalyst::Utils.encode_filter_params(applied_filter_params)}.to_query}"
          nil
        end

        def fetch_records_for_show_or_associated_action
          Catalyst::Authorization.policy_scope(model.name, show_or_associated_action_name)
        end

        def show_or_associated_action_name
          current_action.tab_action? ? :show : controller.action_name
        end

        def validate_selected_ids(selected_ids, redirect_url)
          referrer_params = Rack::Utils.parse_nested_query(redirect_url.query)

          index_action = Catalyst::Models::Action.find_by(model, name: "index")
          records = Catalyst::Authorization.policy_scope(model.name, :index)
          records = records.lazy_preload(*index_action.eager_load_associations) if index_action.eager_load_associations.present?
          records = apply_scopes(records, index_action)

          filter_params = model.filter_params(referrer_params, action: index_action)
          records = Catalyst::Models::Filter.filtered_data(filter_params, records, index_action.filters)

          records.where(id: selected_ids.map(&:to_i)).pluck(:id)
        end

        def filter_redirect(applied_filter_params)
          return unless applied_filter_params.present? && params[:filters].blank? && params[:clear_filters].blank? && !controller.request.xhr?

          redirect_query = controller.request.query_parameters
            .slice("current_ct_page_view_id", Catalyst::PageView::CLEARED_PARAM)
            .merge(filters: Catalyst::Utils.encode_filter_params(applied_filter_params))
          "#{controller.request.path}?#{redirect_query.to_query}"
        end
      end
    end
  end
end
