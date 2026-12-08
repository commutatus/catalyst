module Catalyst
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
            records = Catalyst::Models::Filter.filtered_data(model.filter_params(params, action: current_action), records, current_action.filters)
          end
          records
        end

        # Loads the current action's list view. `records` is the policy-scoped relation
        # the caller authorized; the view applies its scopes, eager loads, sorts, filters
        # and pagination.
        def filter_by(params, records, parent_record: nil, filter_params: {}, view: model.view_for(current_action))
          records ||= Catalyst::Authorization.policy_scope(model.name, current_action.name)
          view.load(params:, filter_params:, records:, context: list_context(view, parent_record:))
        end

        def list_context(view, parent_record: nil)
          Catalyst::Models::Views::Context.new(
            viewer: ::Current.user,
            parent_record:,
            sort_context: ar_object || view.listed_model&.ar_model&.new,
            per_page: controller.instance_variable_get(:@records_per_page)
          )
        end

        def kanban_filter_by(params, records, filter_params = {}, _sort_params = {}, is_turbo_stream: false)
          filtered_result = OpenStruct.new
          ct_model = associated_model || model
          context_object = ar_object || ct_model.ar_model.new
          sort_params = params[:sort]&.permit!&.to_h

          records = Catalyst::Authorization.policy_scope(model.name, :index) if records.nil?
          records = Catalyst::Models::Filter.filtered_data(filter_params, records, model.view_for(current_action).effective_filters)
          final_data_without_sort = records
          final_data = Catalyst::Models::Sort.apply_sorts(ct_model:, records:, sort_params:, ar_object: context_object)

          filtered_result.data = {}
          filtered_result.paging = {}
          filtered_result.paging["next_page"] = true

          group_column = params[:kanban_column_name] || current_action.kanban_attr[:column_name]
          group_record_count = final_data_without_sort.group(group_column).count

          per_page = params[:per_page] || 20
          page = params[:page] || 1
          max_page = (group_record_count.reject { |k, _v| k.nil? }.values.max.to_i / per_page.to_f).ceil
          filtered_result.paging["next_page"] = (page.to_i < max_page)
          filtered_result.column_count = group_record_count.reject { |key, _value| key.blank? }

          column_names = model.ar_model.send(params[:kanban_column_name]&.pluralize || current_action.kanban_attr[:column_name].pluralize).keys
          if current_action.kanban_attr[:only].present?
            column_names &= current_action.kanban_attr[:only]
          elsif current_action.kanban_attr[:exclude].present?
            column_names -= current_action.kanban_attr[:exclude]
          end
          column_names.each do |column|
            total_count = group_record_count[column]
            filtered_result.data[column] = ""
            next if page.to_i > (total_count.to_i / per_page.to_f).ceil

            _, records = pagy(final_data.send(column), items: per_page.to_i)
            filtered_result.data[column] = if is_turbo_stream
              records
            else
              controller.send(:render_to_string, partial: "catalyst/main/kanban_card",
                locals: {ar_collection: records, column_name: column})
            end
          end
          filtered_result
        end

        # Collection custom actions on the index (and tab-scoped ones) list through their
        # own view, which borrows a tab's associated index filters.
        def setup_filtered_records(params, records)
          view = model.view_for(current_action)
          if view.tab?
            assign_instance_variable(:@associated_model, view.listed_model)
            assign_instance_variable(:@filters, view.effective_filters)
          end
          assign_instance_variable(:@applied_filter_params, view.listed_model.filter_params(params, action: view.filter_view.action))
          return handle_filter_redirect if should_redirect_with_filters?(params)

          filter_by(params, records, filter_params: applied_filter_params, view:)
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
          scope_action = current_action.tab_action? ? :show : controller.action_name
          Catalyst::Authorization.policy_scope(model.name, scope_action)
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
