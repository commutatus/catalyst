module CmAdmin
  module Actions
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
          records = "CmAdmin::#{model.name}Policy#{current_action.name.classify}Scope".constantize.new(Current.user,
                                                                                                     model.name.constantize).resolve
        end
        records = CmAdmin::Models::Sort.apply_sorts(cm_model:, records:, sort_params:, ar_object: context_object)
        filter_definition_list ||= if associated_model.present?
                                     associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: 'index')
                                     associated_index_action&.filters || []
                                   else
                                     current_action&.filters || []
                                   end
        final_data = CmAdmin::Models::Filter.filtered_data(filter_params, records, filter_definition_list)
        pagy, records = controller.send(:pagy, final_data)
        filtered_result.data = records
        filtered_result.pagy = pagy
        filtered_result.parent_record = parent_record
        filtered_result.associated_model = associated_model.name if associated_model
        filtered_result
      end

      def kanban_filter_by(params, records, filter_params = {}, _sort_params = {}, is_turbo_stream: false)
        filtered_result = OpenStruct.new
        cm_model = associated_model || model
        context_object = ar_object || cm_model.ar_model.new
        sort_params = params[:sort]&.permit!&.to_h

        records = "CmAdmin::#{model.name}Policy::Scope".constantize.new(Current.user, model.name.constantize).resolve if records.nil?
        filter_definition_list = filter_definitions
        records = CmAdmin::Models::Filter.filtered_data(filter_params, records, filter_definition_list)
        final_data_without_sort = records
        final_data = CmAdmin::Models::Sort.apply_sorts(cm_model:, records:, sort_params:, ar_object: context_object)

        filtered_result.data = {}
        filtered_result.paging = {}
        filtered_result.paging['next_page'] = true

        group_column = params[:kanban_column_name] || current_action.kanban_attr[:column_name]
        group_record_count = final_data_without_sort.group(group_column).count

        per_page = params[:per_page] || 20
        page = params[:page] || 1
        max_page = (group_record_count.reject { |k, _v| k.nil? }.values.max.to_i / per_page.to_f).ceil
        filtered_result.paging['next_page'] = (page.to_i < max_page)
        filtered_result.column_count = group_record_count.reject { |key, _value| key.blank? }

        column_names = model.ar_model.send(params[:kanban_column_name]&.pluralize || current_action.kanban_attr[:column_name].pluralize).keys
        if current_action.kanban_attr[:only].present?
          column_names &= current_action.kanban_attr[:only]
        elsif current_action.kanban_attr[:exclude].present?
          column_names -= current_action.kanban_attr[:exclude]
        end
        column_names.each do |column|
          total_count = group_record_count[column]
          filtered_result.data[column] = ''
          next if page.to_i > (total_count.to_i / per_page.to_f).ceil

          _, records = controller.send(:pagy, final_data.send(column), items: per_page.to_i)
          filtered_result.data[column] = if is_turbo_stream
                                           records
                                         else
                                           controller.send(:render_to_string, partial: 'cm_admin/main/kanban_card',
                                                                              locals: { ar_collection: records, column_name: column })
                                         end
        end
        filtered_result
      end

      def filter_definitions
        if associated_model.present?
          associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: 'index')
          associated_index_action&.filters || []
        else
          current_action&.filters || []
        end
      end

      def setup_filtered_records(params, records)
        records = prepare_records_with_scopes(records)
        filter_model, filter_action = setup_filter_configuration
        assign_ivar(:@applied_filter_params, filter_model.filter_params(params, action: filter_action))
        return handle_filter_redirect if should_redirect_with_filters?(params)

        filter_by(params, records, filter_params: applied_filter_params)
      end

      def prepare_records_with_scopes(records)
        records = apply_scopes(records)
        records = records.includes(model.eager_load_associations) if model.eager_load_associations.present?
        records
      end

      def setup_filter_configuration
        return [model, current_action] unless ctrl_action.tab_action?

        setup_associated_model_filters || [model, current_action]
      end

      def setup_associated_model_filters
        return unless current_action.associated_model_name.present?

        assign_ivar(:@associated_model, CmAdmin::Model.find_by(name: current_action.associated_model_name))
        return unless associated_model

        filter_action = determine_filter_action_for_associated_model
        assign_ivar(:@filters, filter_action.filters)
        [associated_model, filter_action]
      end

      def determine_filter_action_for_associated_model
        associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: 'index')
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
        controller.redirect_to "#{request.path}?#{{ filters: CmAdmin::Utils.encode_filter_params(applied_filter_params) }.to_query}"
      end

      def fetch_records_for_show_or_associated_action
        if current_action.tab_action?
          "CmAdmin::#{model.name}PolicyShowScope".constantize.new(Current.user, model.name.constantize).resolve
        else
          "CmAdmin::#{model.name}Policy#{controller.action_name.classify}Scope".constantize
                                                                             .new(Current.user, model.name.constantize)
                                                                             .resolve
        end
      end

      def load_custom_action_records(action_name, action_params)
        assign_ivar(:@current_action, CmAdmin::Models::Action.find_by(model, name: action_name.to_s))
        return unless current_action

        scoped_model = fetch_records_for_show_or_associated_action
        assign_ivar(:@ar_object, fetch_ar_object(scoped_model, action_params[:id]))
        return ar_object unless current_action.child_records

        assign_ivar(:@reflection, model.ar_model.reflect_on_association(current_action.child_records))
        reflection = controller.instance_variable_get(:@reflection)
        associated_model = if reflection.klass.column_names.include?('type')
                             CmAdmin::Model.find_by(name: reflection.plural_name.classify)
                           else
                             CmAdmin::Model.find_by(name: reflection.klass.name)
                           end
        assign_ivar(:@associated_model, associated_model)

        child_records = ar_object.send(current_action.child_records)

        set_current_ct_page_view

        if current_action.has_one?
          assign_ivar(:@associated_ar_object, load_has_one_record(child_records, action_name))
          return [ar_object, associated_model, associated_ar_object]
        end

        default_view_url = default_ct_page_view_url
        return controller.redirect_to(default_view_url) if default_view_url.present?

        eager_load_associations = current_action.eager_load_associations.presence ||
                                  CmAdmin::Models::Action.find_by(associated_model, name: 'index')&.eager_load_associations.presence
        child_records = child_records.includes(eager_load_associations) if eager_load_associations.present?
        child_records = "CmAdmin::#{model.name}Policy#{action_name.classify}Scope".constantize
                                                                                .new(Current.user, child_records)
                                                                                .resolve
        child_records = apply_scopes(child_records)

        associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: 'index')
        filter_action = associated_index_action || current_action
        assign_ivar(:@filters, filter_action.filters)
        assign_ivar(:@applied_filter_params, associated_model.filter_params(action_params, action: filter_action))
        associated_ar_object = if child_records.is_a? ActiveRecord::Relation
                                 filter_by(action_params, child_records, parent_record: ar_object,
                                                                         filter_params: applied_filter_params)
                               else
                                 child_records
                               end
        assign_ivar(:@associated_ar_object, associated_ar_object)
        [ar_object, associated_model, associated_ar_object]
      end

      def load_has_one_record(child_records, action_name)
        record = child_records.is_a?(ActiveRecord::Relation) ? child_records.first : child_records
        return unless record

        policy_scope_class = "CmAdmin::#{model.name}Policy#{action_name.classify}Scope".safe_constantize
        if policy_scope_class
          scoped = policy_scope_class.new(Current.user, record.class).resolve
          unless scoped.exists?(id: record.id)
            assign_ivar(:@has_one_permission_denied, true)
            return
          end
        end

        scopes = (Array(model.default_scopes) + Array(current_action.scopes)).compact.uniq
        if scopes.present? && record.class.respond_to?(scopes.first)
          scoped_records = record.class.where(id: record.id)
          scopes.each { |scope| scoped_records = scoped_records.send(scope) }
          unless scoped_records.exists?
            assign_ivar(:@has_one_permission_denied, true)
            return
          end
        end

        record
      end

      def validate_selected_ids(selected_ids, redirect_url)
        referrer_params = Rack::Utils.parse_nested_query(redirect_url.query)

        index_action = CmAdmin::Models::Action.find_by(model, name: 'index')
        records = "CmAdmin::#{model.name}PolicyIndexScope".constantize.new(Current.user, model.name.constantize).resolve
        records = records.includes(index_action.eager_load_associations) if index_action.eager_load_associations.present?
        records = apply_scopes(records, index_action)

        filter_params = model.filter_params(referrer_params, action: index_action)
        records = CmAdmin::Models::Filter.filtered_data(filter_params, records, index_action.filters)

        records.where(id: selected_ids.map(&:to_i)).pluck(:id)
      end

      def filter_redirect(applied_filter_params)
        return unless applied_filter_params.present? && params[:filters].blank? && params[:clear_filters].blank? && !controller.request.xhr?

        redirect_query = controller.request.query_parameters
                           .slice('current_ct_page_view_id', CtPageView::CLEARED_PARAM)
                           .merge(filters: CmAdmin::Utils.encode_filter_params(applied_filter_params))
        "#{controller.request.path}?#{redirect_query.to_query}"
      end
    end
  end
end
