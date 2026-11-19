module CmAdmin
  module Actions
    module Helpers
      module Filtering
        def apply_scopes(records, scoped_action = current_action)
          scopes = (Array(model.default_scopes) + Array(scoped_action.scopes)).compact.uniq
          scopes.each do |scope|
            records = records.send(scope)
          end
          records
        end

        def load_dashboard_records
          records = model.ar_model
          records = apply_scopes(records) if current_action.scopes.present?
          if current_action.filters.present?
            records = CmAdmin::Models::Filter.filtered_data(model.filter_params(params, action: current_action), records, current_action.filters)
          end
          records
        end

        def filter_by(params, records, parent_record: nil, filter_params: {}, _sort_params: {}, filter_definition_list: nil)
          filtered_result = OpenStruct.new
          cm_model = associated_model || model
          context_object = ar_object || cm_model.ar_model.new
          sort_params = params[:sort]&.permit!&.to_h
          if records.nil?
            records = CmAdmin::Authorization.policy_scope(model.name, current_action.name)
          end
          records = CmAdmin::Models::Sort.apply_sorts(cm_model:, records:, sort_params:, ar_object: context_object)
          filter_definition_list ||= filter_definitions
          final_data = CmAdmin::Models::Filter.filtered_data(filter_params, records, filter_definition_list)
          estimated_count = estimated_pagination_count(final_data)
          pagy_vars = estimated_count ? {count: estimated_count, estimated_count: true} : {}
          pagy, records = pagy(final_data, pagy_vars)
          filtered_result.data = records
          filtered_result.pagy = pagy
          filtered_result.parent_record = parent_record
          filtered_result.associated_model = associated_model.name if associated_model
          filtered_result
        end

        def estimated_pagination_count(records)
          threshold = CmAdmin.config.count_threshold
          return nil if threshold.blank?

          estimate = records.fast_count
          return nil if estimate.nil? || estimate < threshold

          estimate
        end

        def kanban_filter_by(params, records, filter_params = {}, _sort_params = {}, is_turbo_stream: false)
          filtered_result = OpenStruct.new
          cm_model = associated_model || model
          context_object = ar_object || cm_model.ar_model.new
          sort_params = params[:sort]&.permit!&.to_h

          records = CmAdmin::Authorization.policy_scope(model.name, :index) if records.nil?
          records = CmAdmin::Models::Filter.filtered_data(filter_params, records, filter_definitions)
          final_data = CmAdmin::Models::Sort.apply_sorts(cm_model:, records:, sort_params:, ar_object: context_object)

          filtered_result.data = {}
          filtered_result.paging = {}
          filtered_result.paging["next_page"] = true
          filtered_result.column_names = kanban_column_names

          per_page = params[:per_page] || 20
          page = params[:page] || 1
          requested_column = requested_kanban_column

          # The initial HTML request only renders column shells and counts; cards
          # are loaded per column by turbo-stream requests.
          if requested_column && is_turbo_stream
            load_kanban_column(filtered_result, final_data, requested_column, page: page.to_i, per_page: per_page.to_i, is_turbo_stream:, single_column: true)
          else
            load_kanban_board(filtered_result, final_data, records, page: page.to_i, per_page: per_page.to_i, is_turbo_stream:)
          end

          filtered_result
        end

        def requested_kanban_column
          column = params[:kanban_column].presence
          column if kanban_column_names.include?(column)
        end

        def load_kanban_board(filtered_result, final_data, records, page:, per_page:, is_turbo_stream:)
          group_record_count = records.group(kanban_group_column).count
          filtered_result.column_count = group_record_count.reject { |key, _value| key.blank? }
          filtered_result.paging["next_page"] = next_page_available?(group_record_count, page:, per_page:)

          kanban_column_names.each do |column|
            load_kanban_column(filtered_result, final_data, column, group_record_count:, page:, per_page:, is_turbo_stream:)
          end
        end

        def load_kanban_column(filtered_result, final_data, column, page:, per_page:, is_turbo_stream:, group_record_count: nil, single_column: false)
          filtered_result.data[column] = ""

          return unless is_turbo_stream

          column_scope = final_data.send(column)
          max_page = single_column ? (column_scope.count / per_page.to_f).ceil : (group_record_count[column].to_i / per_page.to_f).ceil
          return if page > max_page

          _, column_records = pagy(column_scope, items: per_page)
          filtered_result.data[column] = column_records
          filtered_result.paging["next_page"] = page < max_page if single_column
        end

        def next_page_available?(group_record_count, page:, per_page:)
          max_count = group_record_count.reject { |key, _value| key.nil? }.values.max.to_i
          page < (max_count / per_page.to_f).ceil
        end

        # Enum keys for the kanban grouping column, read from defined_enums so a
        # user-supplied kanban_column_name can never reach send().
        def kanban_column_names
          enum_name = params[:kanban_column_name].presence || current_action.kanban_attr[:column_name]
          keys = model.ar_model.defined_enums[enum_name.to_s]&.keys || []
          if current_action.kanban_attr[:only].present?
            keys &= current_action.kanban_attr[:only]
          elsif current_action.kanban_attr[:exclude].present?
            keys -= current_action.kanban_attr[:exclude]
          end
          keys
        end

        # Only real table columns may reach group().
        def kanban_group_column
          group_column = params[:kanban_column_name].presence || current_action.kanban_attr[:column_name]
          group_column = current_action.kanban_attr[:column_name] unless model.ar_model.column_names.include?(group_column.to_s)
          group_column
        end

        def filter_definitions
          if associated_model.present?
            associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: "index")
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

          assign_instance_variable(:@associated_model, CmAdmin::Model.find_by(name: current_action.associated_model_name))
          return unless associated_model

          filter_action = determine_filter_action_for_associated_model
          assign_instance_variable(:@filters, filter_action.filters)
          [associated_model, filter_action]
        end

        def determine_filter_action_for_associated_model
          associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: "index")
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
          @pending_redirect = "#{request.path}?#{{filters: CmAdmin::Utils.encode_filter_params(applied_filter_params)}.to_query}"
          nil
        end

        def fetch_records_for_show_or_associated_action
          scope_action = current_action.tab_action? ? :show : controller.action_name
          CmAdmin::Authorization.policy_scope(model.name, scope_action)
        end

        def validate_selected_ids(selected_ids, redirect_url)
          referrer_params = Rack::Utils.parse_nested_query(redirect_url.query)

          index_action = CmAdmin::Models::Action.find_by(model, name: "index")
          records = CmAdmin::Authorization.policy_scope(model.name, :index)
          records = records.lazy_preload(*index_action.eager_load_associations) if index_action.eager_load_associations.present?
          records = apply_scopes(records, index_action)

          filter_params = model.filter_params(referrer_params, action: index_action)
          records = CmAdmin::Models::Filter.filtered_data(filter_params, records, index_action.filters)

          records.where(id: selected_ids.map(&:to_i)).pluck(:id)
        end

        def filter_redirect(applied_filter_params)
          return unless applied_filter_params.present? && params[:filters].blank? && params[:clear_filters].blank? && !controller.request.xhr?

          redirect_query = controller.request.query_parameters
            .slice("current_ct_page_view_id", CtPageView::CLEARED_PARAM)
            .merge(filters: CmAdmin::Utils.encode_filter_params(applied_filter_params))
          "#{controller.request.path}?#{redirect_query.to_query}"
        end
      end
    end
  end
end
