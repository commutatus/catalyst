module CmAdmin
  module Actions
    class Base
      Result = Struct.new(:ar_object, :redirect_url, :success, :error_message, :progressive, keyword_init: true)

      def initialize(action:, ar_model:, params:, controller:)
        @action = action
        @ar_model = ar_model
        @params = params
        @controller = controller
      end

      # == Record & param helpers ==

      def fetch_ar_object(model_object, id)
        return model_object.friendly.find(id) if model_object.respond_to?(:friendly)

        return model_object.find_by!(formatted_id: id) if id.to_s.match?(/\A[A-Z]+-\d+\z/) && model_object.column_names.include?('formatted_id')

        model_object.find(id)
      end

      def resource_params(form_params = params)
        columns = model.ar_model.columns_hash.map do |_key, ar_adapter|
          ar_adapter.sql_type_metadata.sql_type.ends_with?('[]') ? Hash[ar_adapter.name, []] : ar_adapter.name.to_sym
        end
        columns += model.ar_model.stored_attributes.values.flatten
        permittable_fields = model.additional_permitted_fields + columns.reject { |i| CmAdmin::REJECTABLE_FIELDS.include?(i) }
        permittable_fields += attachment_fields(model.ar_model.name.constantize)
        nested_table_fields = get_nested_table_fields(model.available_fields[:new])
        nested_table_fields += get_nested_table_fields(model.available_fields[:edit])
        nested_fields = nested_table_fields.uniq.map do |nested_table_field|
          generate_nested_params(nested_table_field)
        end
        permittable_fields += nested_fields
        model.ar_model.columns.map { |col| permittable_fields << col.name.split('_cents') if col.name.include?('_cents') }
        form_params.require(model.name.underscore.to_sym).permit(*permittable_fields)
      end

      def get_nested_table_fields(fields)
        nested_table_fields = []
        fields.each do |field|
          if field.class == CmAdmin::Models::Row
            nested_table_fields += field.sections.map(&:nested_table_fields).flatten
          elsif field.class == CmAdmin::Models::Section
            nested_table_fields += field.nested_table_fields.flatten
          end
        end
        nested_table_fields.flatten
      end

      def generate_nested_params(nested_table_field)
        nested_ar_model = if nested_table_field.parent_field
                            nested_table_field.parent_field.to_s.classify.constantize
                          else
                            model.ar_model
                          end
        reflection = nested_ar_model.reflect_on_association(nested_table_field.field_name.to_sym)
        table_name = reflection&.class_name&.constantize&.table_name
        association_name = reflection&.name

        column_names = table_name.to_s.classify.constantize.column_names
        column_names = column_names.map { |column_name| column_name.gsub('_cents', '') }
        column_names = column_names.reject { |column_name| CmAdmin::REJECTABLE_FIELDS.include?(column_name) }.map(&:to_sym) + %i[id _destroy]

        if nested_table_field.associated_fields
          nested_table_field.associated_fields.each do |associated_field|
            column_names << generate_nested_params(associated_field)
          end
        end
        column_names += attachment_fields(table_name.to_s.classify.constantize)
        model.additional_permitted_fields.each do |permitted_field|
          next unless permitted_field.is_a?(Hash)

          process_nested_field_attributes(permitted_field, nested_table_field, column_names)
        end
        Hash[
          "#{association_name}_attributes",
          column_names
        ]
      end

      def attachment_fields(model_object)
        model_object.reflect_on_all_associations.map do |reflection|
          next if reflection.options[:polymorphic]

          if reflection.class.name.include?('HasOne')
            reflection.name.to_s.gsub('_attachment', '').gsub('rich_text_', '').to_sym
          elsif reflection.class.name.include?('HasMany')
            Hash[reflection.name.to_s.gsub('_attachments', ''), []]
          end
        end.compact
      end

      def process_nested_field_attributes(permitted_field, nested_table_field, column_names)
        nested_field_key = "#{nested_table_field.field_name}_attributes"

        return unless permitted_field.with_indifferent_access.key?(nested_field_key)

        attrs = permitted_field.with_indifferent_access[nested_field_key]
        process_attribute_array(attrs, column_names) if attrs.is_a?(Array)
      end

      def process_attribute_array(attrs, column_names)
        attrs.each do |attr_item|
          case attr_item
          when Hash
            attr_item.with_indifferent_access.each do |key, value|
              column_names << { key => [] } if value.is_a?(Array)
            end
          when Symbol
            column_names << attr_item
          end
        end
      end

      def prepare_resource(ar_object)
        assign_ivar(:@ar_object, ar_object)
        resource_identifier
        ar_object
      end

      def resource_identifier
        if ar_object.blank? && params[:id].present?
          record, associated, associated_record = load_custom_action_records(controller.action_name, params.permit!)
          assign_ivar(:@ar_object, record)
          assign_ivar(:@associated_model, associated)
          assign_ivar(:@associated_ar_object, associated_record)
          return if controller.performed?
        end
        if defined? "CmAdmin::#{controller.controller_name.classify}Policy".constantize
          controller.send(:authorize, ar_object,
                          policy_class: "CmAdmin::#{controller.controller_name.classify}Policy".constantize)
        end
        aar_model = request.url.split('/')[-2].classify.constantize if params[:aar_id]
        assign_ivar(:@associated_ar_object, fetch_ar_object(aar_model, params[:aar_id])) if params[:aar_id]
        nested_fields = get_nested_table_fields(model.available_fields[:new])
        nested_fields += get_nested_table_fields(model.available_fields[:edit])
        reflections = model.ar_model.reflect_on_all_associations
        assign_ivar(:@reflections, reflections)
        nested_fields.each do |nested_field|
          table_name = nested_field.field_name
          reflection = reflections.select { |x| x if x.name == table_name }.first
          ar_object.send("build_#{table_name}") if controller.action_name == 'new' && reflection.macro != :has_many
        end
      end

      def authorize_with_policy(resource = nil)
        policy_class_name = "CmAdmin::#{controller.controller_name.classify}Policy"
        policy_class = policy_class_name.safe_constantize
        return unless policy_class

        query = current_action&.name&.then { |name| :"#{name}?" }
        controller.send(:authorize, resource || model.ar_model, query, policy_class:)
      end

      # == Responders ==

      def resource_responder
        controller.respond_to do |format|
          if ar_object.save
            clear_progressive_state if current_action && %w[new edit].include?(current_action.name)
            base_redirect_url = if current_action.redirect_to.present?
                                  current_action.redirect_to.call(ar_object)
                                elsif %w[submit_and_add_another save_and_continue].include?(params['commit_action'])
                                  request.referrer
                                elsif params['referrer']
                                  params['referrer']
                                else
                                  cm_admin.send("cm_show_#{model.name.underscore}_path", ar_object)
                                end
            redirect_url = append_cm_bc_to_redirect_url(base_redirect_url)
            ActiveStorage::Attachment.where(id: params['attachment_destroy_ids']).destroy_all if params['attachment_destroy_ids'].present?
            success = if current_action&.name == 'new' && params['commit_action'] == 'submit_and_add_another'
                        show_path = cm_admin.send("cm_show_#{model.name.underscore}_path", ar_object)
                        "#{model&.formatted_name} was created. <a class='toast-link' href='#{show_path}' target='_blank'>View now.</a>".html_safe
                      elsif current_action&.name == 'new'
                        "#{model&.formatted_name} was created."
                      elsif current_action&.name == 'edit'
                        "#{model&.formatted_name} was updated"
                      else
                        "#{ctrl_action&.formatted_name} #{model&.formatted_name} was successful"
                      end
            format.html { controller.redirect_to redirect_url, allow_other_host: true, flash: { success: } }
            name = if ar_object.respond_to?(:formatted_name)
                     ar_object.formatted_name
                   elsif ar_object.respond_to?(:name)
                     ar_object.name
                   else
                     ar_object&.id
                   end
            if params['commit_action'] == 'save_and_continue'
              base_reload_url = cm_admin.send("cm_edit_#{model.name.underscore}_path", ar_object)
              reload_url = append_cm_bc_to_redirect_url(base_reload_url)
            end
            format.json { controller.render json: { message: success, data: { id: ar_object&.id, name: }, reload_url: }, status: :ok }
          else
            format.html do
              if progressive_form?
                store_progressive_errors
                flash.now[:alert] = 'Please correct the errors before continuing'
                controller.render progressive_form_view, status: :unprocessable_entity
              else
                controller.render '/cm_admin/main/new',
                                  alert: "#{ctrl_action&.formatted_name} #{model&.formatted_name} was unsuccessful"
              end
            end
            format.json do
              formatted_error_response = ar_object.errors.full_messages.join(',')
              controller.render json: { message: formatted_error_response }, status: :unprocessable_entity
            end
          end
        end
      rescue StandardError => e
        controller.respond_to do |format|
          format.html { controller.redirect_to request.referrer || cm_admin.send("cm_index_#{model.name.underscore}_path"), alert: e.message }
          format.json { controller.render json: { message: e.message }, status: :unprocessable_entity }
        end
      end

      def append_cm_bc_to_redirect_url(redirect_url)
        return redirect_url if redirect_url.blank? || params[:cm_bc].blank?

        controller.send(:append_cm_bc_to_url, redirect_url, controller.send(:normalize_cm_bc, params[:cm_bc]))
      end

      # == Scoping & filtering ==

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

      # == Drawer helpers ==

      def set_parent_association_from_drawer
        return unless params[:from_field_id].present?

        parent_id, parent_model_from_referer = extract_parent_id_from_referer
        return unless parent_id.present?

        field_id = params[:from_field_id].to_s
        begin
          reflections = ar_object.class.reflect_on_all_associations(:belongs_to)

          reflection = reflections.find { |r| field_id.include?(r.foreign_key.to_s) } ||
                       reflections.find { |r| field_id.include?(r.name.to_s) }

          return unless reflection

          if reflection.polymorphic?
            return unless parent_model_from_referer

            parent_record = parent_model_from_referer.find_by(id: parent_id)
            return unless parent_record

            foreign_type = reflection.foreign_type || "#{reflection.name}_type"
            foreign_key = reflection.foreign_key

            if ar_object.respond_to?("#{foreign_type}=") && ar_object.respond_to?("#{foreign_key}=")
              ar_object.public_send("#{foreign_type}=", parent_record.class.name)
              ar_object.public_send("#{foreign_key}=", parent_record.id)
            end
          else
            parent_model = reflection.klass
            parent_record = parent_model.find_by(id: parent_id)
            return unless parent_record

            if ar_object.respond_to?("#{reflection.name}=")
              ar_object.public_send("#{reflection.name}=", parent_record)
            elsif ar_object.respond_to?("#{reflection.foreign_key}=")
              ar_object.public_send("#{reflection.foreign_key}=", parent_record.id)
            end
          end
        rescue NameError, ActiveRecord::RecordNotFound => e
          Rails.logger.error("Failed to set parent association from drawer: #{field_id} - #{e.message}")
        end
      end

      def extract_parent_id_from_referer
        referer = request.referer
        return [nil, nil] if referer.blank?

        path = begin
          URI.parse(referer).path
        rescue URI::InvalidURIError
          nil
        end
        return [nil, nil] if path.blank?

        route_params = begin
          Rails.application.routes.recognize_path(path)
        rescue ActionController::RoutingError
          nil
        end
        return [nil, nil] unless route_params

        parent_id = route_params[:id]
        parent_model = if route_params[:controller].present?
                         referred_controller_name = route_params[:controller].split('/').last
                         referred_controller_name.classify.safe_constantize
                       end

        [parent_id, parent_model]
      end

      # == Progressive form helpers ==

      def progressive_form?
        current_action&.progressive?
      end

      def progressive_form_state
        return {} unless model && current_action

        state = session[progressive_form_key]
        state ? state.except('saved_at') : {}
      end

      def progressive_form_attributes(form_params)
        attributes = if form_params.key?(model.name.underscore)
                       resource_params(form_params).to_h.reject { |_key, value| file_value?(value) }
                     else
                       {}
                     end
        state = progressive_form_state.merge(attributes).stringify_keys
        session[progressive_form_key] = state.merge('saved_at' => Time.current.to_i)
        state
      end

      # Uploaded files cannot survive the session draft round trip (the session
      # store serializes them into plain hashes), so they are excluded from the
      # draft state instead of crashing ActiveStorage on the next step.
      def file_value?(value)
        return true if value.is_a?(ActionDispatch::Http::UploadedFile)

        value.is_a?(Array) && value.any? { |item| item.is_a?(ActionDispatch::Http::UploadedFile) }
      end

      def progressive_form_params(form_params)
        record = model.ar_model.name.classify.constantize.new(progressive_form_state)
        record.assign_attributes(progressive_form_attributes(form_params))
        assign_ivar(:@ar_object, record)
      end

      def progressive_form_responder(form_params)
        # Authorize on every wizard POST, not just the final submit —
        # intermediate steps must not bypass Pundit.
        resource_identifier
        return if controller.performed?

        step_index = form_params[:step].to_i
        if form_params[:wizard_action_back].present?
          save_progressive_step_index([step_index - 1, 0].max)
          return controller.redirect_to(progressive_form_path)
        end

        unless step_valid?(step_index)
          store_progressive_errors
          flash.now[:alert] = 'Please correct the errors before continuing'
          controller.render(progressive_form_view, status: :unprocessable_entity)
          return
        end

        return advance_to_next_step(step_index) unless last_progressive_step?(step_index)

        resource_responder
        clear_progressive_state if ar_object.errors.empty?
      end

      def save_progressive_step_index(step_index)
        session[progressive_step_key] = step_index
      end

      def saved_progressive_step_index
        session[progressive_step_key]&.to_i
      end

      def progressive_form_view
        current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
      end

      def clear_progressive_state
        session.delete(progressive_form_key)
        session.delete(progressive_step_key)
        session.delete(progressive_form_errors_key)
      end

      # Validation errors are stashed so they survive redirects (error links /
      # stepper jumps). On the next GET only errors belonging to the rendered
      # step — or to no step at all — are restored onto the rebuilt record;
      # errors for other steps stay stashed until their step is rendered.
      def progressive_form_errors_key
        :"#{progressive_session_prefix}_errors"
      end

      def store_progressive_errors
        session[progressive_form_errors_key] = ar_object.errors.messages
      end

      def restore_progressive_errors(record)
        stored = session.delete(progressive_form_errors_key)
        return record unless stored.is_a?(Hash)

        step_index = saved_progressive_step_index || 0
        remaining = {}
        stored.each do |attribute, messages|
          owner = current_action.steps.index { |step| step.field_for_error?(attribute) }
          if owner.nil? || owner == step_index
            Array(messages).each { |message| record.errors.add(attribute, message) }
          else
            remaining[attribute] = messages
          end
        end
        session[progressive_form_errors_key] = remaining if remaining.present?
        record
      end

      def prepare_progressive_form
        return unless progressive_form?

        clear_progressive_state if saved_progressive_step_index.blank?
      end

      def last_progressive_step?(step_index)
        step_index >= current_action.steps.length - 1
      end

      def advance_to_next_step(step_index)
        store_progressive_errors
        save_progressive_step_index(step_index + 1)
        controller.redirect_to(progressive_form_path)
      end

      def step_valid?(step_index)
        ar_object.valid?
        step = current_action.steps[step_index]
        attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step.field_for_error?(attr) }
        attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
        ar_object.errors.empty?
      end

      def progressive_form_path
        if current_action.name == 'new'
          cm_admin.send("cm_new_#{model.name.underscore}_path")
        else
          cm_admin.send("cm_edit_#{model.name.underscore}_path", params[:id])
        end
      end

      def progressive_session_prefix
        "#{CmAdmin::ProgressiveFormHelper::SESSION_KEY_PREFIX}_#{model.name.underscore}_#{current_action.name}_#{params[:id] || 'new'}"
      end

      def progressive_form_key
        :"#{progressive_session_prefix}"
      end

      def progressive_step_key
        :"#{progressive_session_prefix}_step"
      end

      # == CT page view helpers ==

      def set_current_ct_page_view
        assign_ivar(:@current_ct_page_view, CtPageView.find_by(id: params[:current_ct_page_view_id], owner: Current.user))

        assign_ivar(:@records_per_page, requested_per_page || current_ct_page_view&.records_per_page || ::DEFAULT_PER_PAGE)
        Pagy::VARS[:items] = controller.instance_variable_get(:@records_per_page)

        available_fields = model.available_fields[ctrl_action&.name] || []
        assign_ivar(:@available_fields, available_fields)

        visible_columns = current_ct_page_view&.visible_columns
        hidden_columns = current_ct_page_view&.hidden_columns

        if (visible_columns.blank? && hidden_columns.blank?) || ctrl_action.blank?
          assign_ivar(:@selected_columns, available_fields)
          assign_ivar(:@hidden_columns, [])
          return
        end

        available_field_names = available_fields.map { |field| field.field_name.to_s }

        visible_columns &= available_field_names
        hidden_columns &= available_field_names

        new_fields = available_field_names - (visible_columns + hidden_columns)

        selected_columns = visible_columns.map do |column_name|
          available_fields.select { |field| field.field_name.to_s == column_name }
        end.flatten
        selected_columns += available_fields.select { |field| new_fields.include?(field.field_name.to_s) }
        assign_ivar(:@selected_columns, selected_columns)

        assign_ivar(:@hidden_columns, hidden_columns.map do |column_name|
          available_fields.select { |field| field.field_name.to_s == column_name }
        end.flatten)
      end

      def default_ct_page_view_url
        return unless apply_default_ct_page_view?

        page_views_for(model.name, associated_model&.name || '')
          .find_by(is_default: true)
          &.apply_url(request.url)
      end

      def apply_default_ct_page_view?
        request.get? && request.format.html? && !request.xhr? && !controller.send(:turbo_frame_request?) &&
          params[:current_ct_page_view_id].blank? &&
          params[CtPageView::CLEARED_PARAM].blank? &&
          params[:filters].blank? &&
          params[:clear_filters].blank?
      end

      def requested_per_page
        per_page = params[:per_page].to_i
        per_page if per_page_options.include?(per_page)
      end

      def per_page_options
        defined?(::PER_PAGE_OPTIONS) ? ::PER_PAGE_OPTIONS : [10, 20, 50, 100]
      end

      def page_views_for(ar_model_name, associated_ar_model_name)
        CtPageView.where(
          owner: Current.user,
          ar_model_name: ar_model_name,
          associated_ar_model_name: associated_ar_model_name
        ).order(updated_at: :desc)
      end

      private

      attr_reader :action, :ar_model, :params, :controller

      def model = controller.instance_variable_get(:@model)
      def current_action = controller.instance_variable_get(:@current_action)
      def ctrl_action = controller.instance_variable_get(:@action)
      def ar_object = controller.instance_variable_get(:@ar_object)
      def associated_model = controller.instance_variable_get(:@associated_model)
      def associated_ar_object = controller.instance_variable_get(:@associated_ar_object)
      def applied_filter_params = controller.instance_variable_get(:@applied_filter_params)
      def current_ct_page_view = controller.instance_variable_get(:@current_ct_page_view)
      def session = controller.session
      def request = controller.request
      def flash = controller.flash
      def cm_admin = controller.send(:cm_admin)

      def assign_ivar(name, value) = controller.instance_variable_set(name, value)
    end
  end
end
