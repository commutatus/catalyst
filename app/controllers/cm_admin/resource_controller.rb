module CmAdmin
  class ResourceController < ApplicationController
    include Pundit::Authorization
    include Pagy::Backend
    include CmAdmin::ApplicationHelper
    include CmAdmin::ViewHelpers
    helper CmAdmin::ViewHelpers
    helper ::LocalTimeHelper

    skip_before_action :verify_authenticity_token, only: :reset_sort_columns
    before_action :set_current_user_permission
    before_action :set_current_request_context

    def cm_index(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'index')
      clear_all_progressive_form_states
      @alerts = @current_action.alerts
      @filters = @current_action.filters
      # Based on the params the filter and pagination object to be set
      authorize_with_policy(@ar_object)

      records = "CmAdmin::#{@model.name}PolicyIndexScope".constantize.new(Current.user, @model.name.constantize).resolve
      records = records.includes(@current_action.eager_load_associations) if @current_action.eager_load_associations.present?
      records = apply_scopes(records)

      assign_user_cm_index_preferences(@model.name) if @model.present?

      @applied_filter_params = @model.filter_params(params, action: @current_action)
      if @applied_filter_params.present? && params[:filters].blank? && params[:clear_filters].blank? && !request.xhr?
        return redirect_to "#{request.path}?#{{ filters: @applied_filter_params }.to_query}"
      end

      @ar_object = if params[:view_type] == 'kanban'
                     kanban_filter_by(params, records, @model.filter_params(params), is_turbo_stream: request.format.turbo_stream?)
                   else
                     filter_by(params, records, filter_params: @applied_filter_params)
                   end

      respond_to do |format|
        if params[:view_type] == 'kanban'
          if turbo_frame_request?
            format.html { render partial: '/cm_admin/main/kanban' }
          else
            format.turbo_stream { render "/cm_admin/main/#{action_name}" }
            format.html { render "/cm_admin/main/#{action_name}" }
          end
        elsif params[:view_type] == 'card'
          if turbo_frame_request?
            format.html { render partial: '/cm_admin/main/card' }
          else
            format.html { render "/cm_admin/main/#{action_name}" }
          end
        elsif turbo_frame_request?
          format.html { render partial: '/cm_admin/main/table' }
        else
          format.html { render "/cm_admin/main/#{action_name}" }
        end
      end
    end

    def cm_dashboard(params)
      dashboard_action_name = action_name
      @current_action = CmAdmin::Models::Action.find_by(@model, name: dashboard_action_name)
      @alerts = @current_action.alerts
      authorize_with_policy

      @applied_filter_params = @model.filter_params(params, action: @current_action)
      if @applied_filter_params.present? && params[:filters].blank? && params[:clear_filters].blank? && !request.xhr?
        return redirect_to "#{request.path}?#{{ filters: @applied_filter_params }.to_query}"
      end

      records = @model.ar_model
      records = apply_scopes(records) if @current_action.scopes.present?
      if @current_action.filters.present?
        records = CmAdmin::Models::Filter.filtered_data(@model.filter_params(params, action: @current_action), records, @current_action.filters)
      end
      @ar_object = records
      respond_to do |format|
        if turbo_frame_request? || request.xhr?
          format.html { render partial: '/cm_admin/main/dashboard_container' }
        else
          format.html { render '/cm_admin/main/dashboard' }
        end
      end
    end

    def cm_show(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'show')
      clear_all_progressive_form_states
      scoped_model = "CmAdmin::#{@model.name}PolicyShowScope".constantize.new(Current.user, @model.name.constantize).resolve
      @ar_object = fetch_ar_object(scoped_model, params[:id])
      @alerts = @current_action.alerts
      resource_identifier
      respond_to do |format|
        if request.xhr?
          format.html { render partial: '/cm_admin/main/show_content', locals: { via_xhr: true } }
        else
          format.html { render '/cm_admin/main/' + action_name }
        end
        format.json { render json: @ar_object.to_builder.target! }
      end
    end

    def cm_new(_params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'new')
      clear_progressive_form_state if progressive_form? && params[:step].blank?
      @ar_object = @model.ar_model.new(progressive_form_state)
      @alerts = @current_action.alerts
      set_progressive_form_progress if progressive_form?
      resource_identifier
      respond_to do |format|
        format.html { render '/cm_admin/main/' + action_name }
      end
    end

    def cm_edit(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'edit')
      clear_progressive_form_state if progressive_form? && params[:step].blank?
      @ar_object = fetch_ar_object(@model.ar_model.name.classify.constantize, params[:id])
      @ar_object.assign_attributes(progressive_form_state) if progressive_form?
      @alerts = @current_action.alerts
      set_progressive_form_progress if progressive_form?
      resource_identifier
      respond_to do |format|
        format.html { render '/cm_admin/main/' + action_name }
      end
    end

    def cm_update(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'edit')
      @ar_object = fetch_ar_object(@model.ar_model.name.classify.constantize, params[:id])
      @ar_object.assign_attributes(progressive_form? ? progressive_form_attributes(params) : resource_params(params))
      return progressive_form_responder(params) if progressive_form?

      resource_identifier
      resource_responder
    end

    def cm_create(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'new')
      if progressive_form?
        progressive_form_params(params)
        return progressive_form_responder(params)
      end

      @ar_object = @model.ar_model.name.classify.constantize.new(resource_params(params))
      resource_identifier
      resource_responder
    end

    def cm_destroy(params)
      @ar_object = fetch_ar_object(@model.ar_model.name.classify.constantize, params[:id])

      referrer_query = request.referrer.present? ? Rack::Utils.parse_nested_query(URI.parse(request.referrer).query) : {}
      cm_bc = referrer_query['cm_bc'] || {}

      redirect_url = if params[:from_action] == 'show' && cm_bc['model'].present? && cm_bc['id'].present? && cm_bc['associated'].present?
                       cm_admin.send("cm_#{cm_bc['associated'].pluralize}_#{cm_bc['model']}_path", cm_bc['id'])
                     elsif params[:from_action] == 'show'
                       cm_admin.send("cm_index_#{@model.name.underscore}_path")
                     else
                       request.referrer || cm_admin.send("cm_index_#{@model.name.underscore}_path")
                     end
      resource_identifier
      respond_to do |format|
        if @ar_object.destroy
          format.html { redirect_to redirect_url, flash: { success: "#{@model.formatted_name} was deleted" } }
        else
          error_message = @ar_object.errors.full_messages.any? ? @ar_object.errors.full_messages.join(', ') : "#{@model.formatted_name} could not be deleted"
          if params[:from_action] == 'show'
            show_url = cm_admin.send("cm_show_#{@model.name.underscore}_path", @ar_object.id)
            format.html do
              redirect_to show_url,
                          flash: { custom_action_error: render_alert_flash(header: "#{@model.formatted_name} Deletion Failed", body: error_message,
                                                                           icon: 'fa fa-exclamation-triangle') }
            end
          else
            format.html { redirect_to redirect_url, alert: error_message }
          end
        end
      end
    end

    def cm_import(params)
      @model = Model.find_by({ name: controller_name.classify })
      params[:file_import][:associated_model_name] ||= @model.name
      allowed_params = params.permit(file_import: %i[associated_model_name associated_model_id import_file]).to_h
      file_import = ::FileImport.new(allowed_params[:file_import])
      file_import.added_by = Current.user
      if @model.importer.present?
        file_import.action_name = @model.current_action&.formatted_name
        file_import.importer_class_name = @model.importer.class_name
        file_import.import_type = @model.importer.importer_type.to_s
      end
      respond_to do |format|
        if file_import.save! && has_valid_policy(file_import, 'show')
          format.html do
            redirect_to cm_admin.send("cm_show_file_import_path", file_import.id),
                        flash: { success: 'Your import is queued, it will be processed soon!' }
          end
        else
          format.html do
            redirect_back fallback_location: cm_admin.send("cm_index_#{@model.name.underscore}_path"),
                          flash: { success: 'Your import is successfully queued.' }
          end
        end
      end
    end

    def import_form
      @model = Model.find_by({ name: controller_name.classify })
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'import')
      @action = @current_action
      @model.current_action = @current_action
      @importer = @model.importer
      @submit_button_text = @model.instance_variable_get(:@submit_button_text) || 'Import'
      @ar_object = ::FileImport.new
      @ar_object.associated_model_name = params[:associated_model_name] || @model&.name
      @ar_object.associated_model_id = params[:associated_model_id]
      respond_to do |format|
        format.html { render '/cm_admin/main/import' }
      end
    end

    def cm_index_preference
      if params.dig(:cm_index_preference, :associated_ar_model_name).present?
        cm_index_preference = CmIndexPreference.where(user_id: Current.user.id,
                                                      ar_model_name: params.dig(:cm_index_preference, :associated_ar_model_name).presence,
                                                      associated_ar_model_name: params[:cm_index_preference][:ar_model_name]).first_or_initialize
      else
        cm_index_preference = CmIndexPreference.where(user_id: Current.user.id,
                                                      ar_model_name: params[:cm_index_preference][:ar_model_name],
                                                      associated_ar_model_name: nil).first_or_initialize
      end
      if params.dig(:cm_index_preference, :visible_columns).present?
        cm_index_preference.visible_columns = params[:cm_index_preference][:visible_columns]
      end
      cm_index_preference.hidden_columns = params[:cm_index_preference][:hidden_columns] if params.dig(:cm_index_preference, :hidden_columns).present?
      if cm_index_preference.hidden_columns.present? && cm_index_preference.visible_columns.present?
        cm_index_preference.hidden_columns = cm_index_preference.hidden_columns - cm_index_preference.visible_columns
      end
      cm_index_preference.records_per_page = params[:cm_index_preference][:per_page].to_i if params.dig(:cm_index_preference, :per_page).present?
      respond_to do |format|
        if cm_index_preference.save!
          format.html do
            redirect_back fallback_location: cm_index_path_for(cm_index_preference.ar_model_name) || main_app.root_path,
                          notice: 'Your preferences have been saved!'
          end
        else
          format.html do
            redirect_back fallback_location: cm_index_path_for(cm_index_preference.ar_model_name) || main_app.root_path,
                          alert: 'Your preferences is not saved.'
          end
        end
      end
    end

    def reset_cm_index_preference
      preference_params = params[:cm_index_preference]
      ar_model_name = preference_params[:associated_ar_model_name].presence || preference_params[:ar_model_name]
      associated_ar_model_name = preference_params[:associated_ar_model_name].present? ? preference_params[:ar_model_name] : nil
      cm_index_preference = CmIndexPreference.find_by(user_id: Current.user.id,
                                                      ar_model_name: ar_model_name,
                                                      associated_ar_model_name: associated_ar_model_name)
      destroyed = cm_index_preference&.destroy

      respond_to do |format|
        format.html do
          message = destroyed ? { notice: 'Your preferences have been reset to default.' } : { alert: 'Unable to reset preferences.' }
          redirect_back fallback_location: cm_index_path_for(ar_model_name) || main_app.root_path, **message
        end
      end
    end

    def assign_user_cm_index_preferences(ar_model_name)
      if @associated_model.present?
        @cm_index_preference = CmIndexPreference.find_by(user_id: Current.user.id, ar_model_name: @model.name,
                                                         associated_ar_model_name: @associated_model.name)
        @available_fields = @model.available_fields[@action.name.to_sym]
      else
        @cm_index_preference = CmIndexPreference.find_by(user_id: Current.user.id, ar_model_name: ar_model_name,
                                                         associated_ar_model_name: nil)
        @available_fields = @model.available_fields[:index]
      end
      if @cm_index_preference&.visible_columns.present? || @cm_index_preference&.hidden_columns.present?
        # Find all field names from available_fields
        available_field_names = @available_fields.map { |field| field.field_name.to_s }

        # Ensure visible_columns and hidden_columns only contain valid fields
        visible_columns = @cm_index_preference.visible_columns & available_field_names
        hidden_columns = @cm_index_preference.hidden_columns & available_field_names

        # Find any new fields not present in either visible or hidden columns
        new_fields = available_field_names - (visible_columns + hidden_columns)

        # Add new fields to selected_columns by default
        @selected_columns = visible_columns.map do |column_name|
          @available_fields.select { |field| field.field_name.to_s == column_name }
        end.flatten

        @selected_columns += @available_fields.select { |field| new_fields.include?(field.field_name.to_s) }

        @hidden_columns = hidden_columns.map do |column_name|
          @available_fields.select { |field| field.field_name.to_s == column_name }
        end.flatten
      else
        @selected_columns = @available_fields
        @hidden_columns = []
      end
      Pagy::VARS[:items] = @cm_index_preference&.records_per_page || ::DEFAULT_PER_PAGE
    end

    def cm_bulk_action(params)
      @model = Model.find_by({ name: controller_name.classify })
      @bulk_action_processor = CmAdmin::BulkActionProcessor.new(@action, @model, params)
      execution_mode = @action.execution_mode.to_sym
      action_name = @action.display_name || @action.name.humanize
      execution_mode == :bulk ? @bulk_action_processor.perform_bulk_action : @bulk_action_processor.perform_individual_action

      successful_records = @bulk_action_processor.success_records
      failed_records = @bulk_action_processor.invalid_records
      redirect_url = URI.parse(request.referrer)
      query_params = URI.decode_www_form(redirect_url.query || '').to_h
      selected_ids = params[:selected_ids]&.split(',') || []
      valid_ids = validate_selected_ids(selected_ids, redirect_url)

      if valid_ids.present?
        query_params['selected_ids'] = valid_ids.join(',')
      else
        query_params.delete('selected_ids')
      end

      respond_to do |format|
        if successful_records.present? || (execution_mode == :bulk && failed_records.blank?)
          default_success_message = if execution_mode == :bulk
                                      "Your #{action_name} was processed successfully"
                                    else
                                      "#{successful_records.size} rows were processed successfully"
                                    end
          message_alert = @action.success_message.call(successful_records).presence
          set_alert(
            type: :success,
            header: message_alert&.dig(:header),
            message: message_alert&.dig(:body) || default_success_message,
            icon: message_alert&.dig(:icon) || 'fa fa-check-circle'
          )
        end

        if failed_records.present?
          failed_errors = failed_records.map { |r| "<li>#{r.formatted_error_message}</li>" }.join
          default_error_message = "<div><b>#{failed_records.size} rows were unsuccessful</b></div><ul>#{failed_errors}</ul>"
          message_alert = @action.error_message.call(failed_records).presence
          set_alert(
            type: :error,
            header: message_alert&.dig(:header),
            message: message_alert&.dig(:body) || default_error_message,
            icon: message_alert&.dig(:icon) || 'fa fa-circle-xmark'
          )
          failed_ids = failed_records.map(&:failed_id).flatten.map(&:to_i)
          valid_failed_ids = (failed_ids & valid_ids.map(&:to_i)).join(',')
          query_params['selected_ids'] = valid_failed_ids if valid_failed_ids.present?
        end
        redirect_url.query = URI.encode_www_form(query_params)
        format.html { redirect_to redirect_url.to_s }
        format.json do
          if failed_records.present?
            failed_errors = failed_records.map { |r| "<li>#{r.formatted_error_message}</li>" }.join
            error_message_alert = @action.error_message.call(failed_records).presence
            render json: { status: 'error', message: error_message_alert&.dig(:body) || "<ul>#{failed_errors}</ul>" }, status: :unprocessable_entity
          else
            render json: { status: 'success', redirect_url: redirect_url.to_s }
          end
        end
      end
    end

    def cm_history(_params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'history')
      resource_identifier
      respond_to do |format|
        format.html { render '/cm_admin/main/history' }
      end
    end

    def cm_custom_method(params)
      @current_action = @action
      records = fetch_records_for_show_or_associated_action
      if @action.parent == 'index'
        @ar_object = setup_filtered_records(params, records)
        return if performed?
      else
        resource_identifier
      end
      @alerts = @current_action.alerts

      respond_to { |format| respond_for_custom_method(format, params) }
    end

    def cm_mentions(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: 'mentions')
      if defined? "CmAdmin::#{controller_name.classify}Policy".constantize
        authorize @ar_object, policy_class: "CmAdmin::#{controller_name.classify}Policy".constantize
      end

      records = "CmAdmin::#{@model.name}PolicyMentionScope".constantize.new(Current.user, @model.name.constantize).resolve
      records = records.includes(@current_action.eager_load_associations) if @current_action.eager_load_associations.present?
      records = apply_scopes(records)

      search_query = params.delete(:filter)
      params[:filters] = { search: search_query } if search_query.present?

      index_action = CmAdmin::Models::Action.find_by(@model, name: 'index')
      @applied_filter_params = @model.filter_params(params, action: index_action)
      @ar_object = filter_by(params, records, filter_params: @applied_filter_params, filter_definition_list: index_action&.filters)

      respond_to do |format|
        format.html { render partial: 'cm_admin/main/mentions_list', collection: @ar_object.data, as: :mention_model_record }
      end
    end

    def custom_action_modal
      @model = Model.find_by({ name: controller_name.classify })
      scoped_model = "CmAdmin::#{@model.name}Policy#{params[:action_name].classify}Scope".constantize.new(Current.user,
                                                                                                          @model.name.constantize).resolve
      @ar_object = fetch_ar_object(scoped_model, params[:id])
      @current_action = CmAdmin::Models::Action.find_by(@model, name: params[:action_name])
      if params[:action_name] == 'destroy'
        render partial: '/layouts/destroy_action_modal',
               locals: { ar_object: @ar_object,
                         from_action: 'custom_action_modal',
                         current_action: @current_action }
      else
        render partial: '/layouts/custom_action_modal',
               locals: { custom_action: @current_action,
                         ar_object: @ar_object }
      end
    end

    def reset_sort_columns
      @model = Model.find_by({ name: controller_name.classify })
      @model.default_sort_column = nil
      @model.default_sort_direction = nil
      @model.default_sort_datatype = 'STRING'
    end

    def fetch_drawer
      @model = Model.find_by({ name: controller_name.classify })
      return if @model.blank?

      @drawer_parent_id = extract_parent_id_from_referer if params[:from_field_id].present?

      if %w[show edit].include?(params[:action_name])
        @action = CmAdmin::Models::Action.find_by(@model, name: params[:action_name])
        scoped_model = "CmAdmin::#{@model.name}Policy::#{params[:action_name].capitalize}Scope".constantize.new(Current.user,
                                                                                                                @model.name.constantize).resolve
        @ar_object = fetch_ar_object(scoped_model, params[:ar_object_id])
        @alerts = @action.alerts
        if params[:action_name] == 'show'
          render partial: 'layouts/drawer_show'
        else
          render partial: 'layouts/drawer_form', locals: { drawer_title: @action.page_title }
        end
      else
        action_page_title = CmAdmin::Models::Action.find_by(@model, name: 'new').page_title
        drawer_title = action_page_title.presence || "New #{@model&.formatted_name}"
        @ar_object = @model.ar_model.new
        # Auto-set parent association if drawer opened from a parent form
        set_parent_association_from_drawer if @drawer_parent_id.present?
        render partial: 'layouts/drawer_form', locals: { drawer_title:, from_field_id: params[:from_field_id],
                                                         field_name: params[:field_name] }
      end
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

    def progressive_form?
      @current_action&.steps.present?
    end

    def set_progressive_form_progress
      steps = @current_action.steps
      step_index = params[:step].to_i
      step_index = 0 if step_index.negative? || step_index >= steps.length
      @progressive_step_index = step_index
      @progressive_form_progress = ((step_index + 1).to_d / steps.length.to_d) * 100
    end

    def progressive_form_key
      :"cm_admin_progressive_form_#{@model.name.underscore}_#{@current_action.name}_#{params[:id] || 'new'}"
    end

    def clear_progressive_form_state
      session.delete(progressive_form_key)
    end

    def clear_all_progressive_form_states
      keys = session.keys.select { |key| key.to_s.start_with?("cm_admin_progressive_form_#{@model.name.underscore}_") }
      keys.each { |key| session.delete(key) }
    end

    def progressive_form_state
      return {} unless progressive_form?

      session[progressive_form_key] || {}
    end

    def progressive_form_attributes(params)
      state = progressive_form_state.merge(resource_params(params).to_h)
      session[progressive_form_key] = state
      state
    end

    def progressive_form_params(params)
      @ar_object = @model.ar_model.name.classify.constantize.new(progressive_form_state)
      state = progressive_form_attributes(params)
      @ar_object.assign_attributes(state)
    end

    def progressive_form_responder(params)
      step_index = params[:step].to_i
      action = @current_action
      @model.current_action = action
      return redirect_to progressive_form_url(step_index - 1) if params[:wizard_action_back].present?

      # Validate the current step's fields before proceeding
      unless progressive_step_valid?(step_index)
        set_progressive_form_progress
        render progressive_form_view, alert: 'Please correct the errors before continuing', status: :unprocessable_entity
        return
      end

      # On the last step, attempt to save the record
      if step_index >= action.steps.length - 1
        resource_identifier
        resource_responder
        session.delete(progressive_form_key) if @ar_object.persisted?
        return
      end

      # Intermediate step: advance to next step
      redirect_to progressive_form_url(step_index + 1)
    end

    def progressive_step_valid?(step_index)
      @ar_object.valid?
      current_fields = @current_action.steps[step_index].entities.flat_map do |entity|
        entity.respond_to?(:section_fields) ? entity.section_fields.map { |field| field[:object].field_name.to_sym } : []
      end
      attributes_to_remove = @ar_object.errors.map(&:attribute).reject { |attr| current_fields.include?(attr.to_sym) }
      attributes_to_remove.each { |attr| @ar_object.errors.delete(attr) }
      @ar_object.errors.empty?
    end

    def progressive_form_url(step_index)
      path = if @current_action.name == 'new'
               cm_admin.send("cm_new_#{@model.name.underscore}_path")
             else
               cm_admin.send("cm_edit_#{@model.name.underscore}_path", params[:id])
             end
      "#{path}?step=#{step_index}"
    end

    def progressive_form_view
      @current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
    end

    def resource_identifier
      if !@ar_object.present? && params[:id].present?
        @ar_object, @associated_model, @associated_ar_object = load_custom_action_records(action_name,
                                                                                          params.permit!)
      end
      if defined? "CmAdmin::#{controller_name.classify}Policy".constantize
        authorize @ar_object,
                  policy_class: "CmAdmin::#{controller_name.classify}Policy".constantize
      end
      aar_model = request.url.split('/')[-2].classify.constantize if params[:aar_id]
      @associated_ar_object = fetch_ar_object(aar_model, params[:aar_id]) if params[:aar_id]
      nested_fields = get_nested_table_fields(@model.available_fields[:new])
      nested_fields += get_nested_table_fields(@model.available_fields[:edit])
      @reflections = @model.ar_model.reflect_on_all_associations
      nested_fields.each do |nested_field|
        table_name = nested_field.field_name
        reflection = @reflections.select { |x| x if x.name == table_name }.first
        @ar_object.send("build_#{table_name}") if action_name == 'new' && reflection.macro != :has_many
      end
    end

    def resource_responder
      respond_to do |format|
        if @ar_object.save
          redirect_url = if @current_action.redirect_to.present?
                           @current_action.redirect_to.call(@ar_object)
                         elsif %w[submit_and_add_another save_and_continue].include?(params['commit_action'])
                           request.referrer
                         elsif params['referrer']
                           params['referrer']
                         else
                           cm_admin.send("cm_show_#{@model.name.underscore}_path", @ar_object)
                         end
          ActiveStorage::Attachment.where(id: params['attachment_destroy_ids']).destroy_all if params['attachment_destroy_ids'].present?
          success = if @current_action&.name == 'new' && params['commit_action'] == 'submit_and_add_another'
                      "#{@model&.formatted_name} was created. <a class='toast-link' href='#{cm_admin.send("cm_show_#{@model.name.underscore}_path",
                                                                                                          @ar_object)}' target='_blank'>View now.</a>".html_safe
                    elsif @current_action&.name == 'new'
                      "#{@model&.formatted_name} was created."
                    elsif @current_action&.name == 'edit'
                      "#{@model&.formatted_name} was updated"
                    else
                      "#{@action&.formatted_name} #{@model&.formatted_name} was successful"
                    end
          format.html { redirect_to redirect_url, allow_other_host: true, flash: { success: } }
          name = if @ar_object.respond_to?(:formatted_name)
                   @ar_object.formatted_name
                 elsif @ar_object.respond_to?(:name)
                   @ar_object.name
                 else
                   @ar_object&.id
                 end
          reload_url =  cm_admin.send("cm_edit_#{@model.name.underscore}_path", @ar_object) if params['commit_action'] == 'save_and_continue'
          format.json { render json: { message: success, data: { id: @ar_object&.id, name: }, reload_url: }, status: :ok }
        else
          format.html do
            if progressive_form?
              set_progressive_form_progress
              render progressive_form_view, alert: 'Please correct the errors before continuing', status: :unprocessable_entity
            else
              render '/cm_admin/main/new', alert: "#{@action&.formatted_name} #{@model&.formatted_name} was unsuccessful"
            end
          end
          format.json do
            formatted_error_response = @ar_object.errors.full_messages.join(',')
            render json: { message: formatted_error_response }, status: :unprocessable_entity
          end
        end
      end
    rescue StandardError => e
      respond_to do |format|
        format.html { redirect_to request.referrer || cm_admin.send("cm_index_#{@model.name.underscore}_path"), alert: e.message }
        format.json { render json: { message: e.message }, status: :unprocessable_entity }
      end
    end

    def load_custom_action_records(action_name, params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: action_name.to_s)
      return unless @current_action

      scoped_model = fetch_records_for_show_or_associated_action
      @ar_object = fetch_ar_object(scoped_model, params[:id])
      return @ar_object unless @current_action.child_records

      @reflection = @model.ar_model.reflect_on_association(@current_action.child_records)
      @associated_model = if @reflection.klass.column_names.include?('type')
                            CmAdmin::Model.find_by(name: @reflection.plural_name.classify)
                          else
                            CmAdmin::Model.find_by(name: @reflection.klass.name)
                          end

      child_records = @ar_object.send(@current_action.child_records)

      # Handle has_one relationship differently - no pagination/filtering needed
      if @current_action.has_one?
        @associated_ar_object = load_has_one_record(child_records, action_name)
        return [@ar_object, @associated_model, @associated_ar_object]
      end

      eager_load_associations = @current_action.eager_load_associations.presence ||
                                CmAdmin::Models::Action.find_by(@associated_model, name: 'index')&.eager_load_associations.presence
      child_records = child_records.includes(eager_load_associations) if eager_load_associations.present?
      child_records = "CmAdmin::#{@model.name}Policy#{action_name.classify}Scope".constantize
                                                                                 .new(Current.user, child_records)
                                                                                 .resolve
      child_records = apply_scopes(child_records)
      assign_user_cm_index_preferences(@associated_model.name) if @associated_model.present?

      associated_index_action = CmAdmin::Models::Action.find_by(@associated_model, name: 'index')
      filter_action = associated_index_action || @current_action
      @applied_filter_params = @associated_model.filter_params(params, action: filter_action)
      @associated_ar_object = if child_records.is_a? ActiveRecord::Relation
                                filter_by(params, child_records, parent_record: @ar_object, filter_params: @applied_filter_params)
                              else
                                child_records
                              end
      [@ar_object, @associated_model, @associated_ar_object]
    end

    def load_has_one_record(child_records, action_name)
      record = child_records.is_a?(ActiveRecord::Relation) ? child_records.first : child_records
      return unless record

      # Apply policy scope to verify user can view this has_one record
      policy_scope_class = "CmAdmin::#{@model.name}Policy#{action_name.classify}Scope".safe_constantize
      if policy_scope_class
        scoped = policy_scope_class.new(Current.user, record.class).resolve
        unless scoped.exists?(id: record.id)
          @has_one_permission_denied = true
          return
        end
      end

      # Apply action scopes
      scopes = (Array(@model.default_scopes) + Array(@current_action.scopes)).compact.uniq
      if scopes.present? && record.class.respond_to?(scopes.first)
        scoped_records = record.class.where(id: record.id)
        scopes.each { |scope| scoped_records = scoped_records.send(scope) }
        unless scoped_records.exists?
          @has_one_permission_denied = true
          return
        end
      end

      record
    end

    def apply_scopes(records, action = @current_action)
      scopes = (Array(@model.default_scopes) + Array(action.scopes)).compact.uniq
      scopes.each do |scope|
        records = records.send(scope)
      end
      records
    end

    def filter_by(params, records, parent_record: nil, filter_params: {}, _sort_params: {}, filter_definition_list: nil)
      filtered_result = OpenStruct.new
      cm_model = @associated_model || @model
      cm_model.ar_model&.columns&.map { |x| x.name.to_sym }
      context_object = @ar_object || cm_model.ar_model.new
      sort_column = cm_model.effective_sort_column(context_object, params[:sort_column])
      sort_direction = params[:sort_direction] || cm_model.default_sort_direction
      sort_datatype = params[:sort_datatype] || cm_model.default_sort_datatype
      if records.nil?
        records = "CmAdmin::#{@model.name}Policy#{@current_action.name.classify}Scope".constantize.new(Current.user,
                                                                                                       @model.name.constantize).resolve
      end
      records = CmAdmin::Models::Filter.sort_records(cm_model, records, sort_column, sort_direction, sort_datatype) if sort_column.present?
      filter_definition_list ||= if @associated_model.present?
                                   associated_index_action = CmAdmin::Models::Action.find_by(@associated_model, name: 'index')
                                   associated_index_action&.filters || []
                                 else
                                   @current_action&.filters || []
                                 end
      final_data = CmAdmin::Models::Filter.filtered_data(filter_params, records, filter_definition_list)
      pagy, records = pagy(final_data)
      filtered_result.data = records
      filtered_result.pagy = pagy
      filtered_result.parent_record = parent_record
      filtered_result.associated_model = @associated_model.name if @associated_model
      filtered_result
    end

    def kanban_filter_by(params, records, filter_params = {}, _sort_params = {}, is_turbo_stream: false)
      filtered_result = OpenStruct.new
      cm_model = @associated_model || @model
      context_object = @ar_object || cm_model.ar_model.new
      sort_column = cm_model.effective_sort_column(context_object, params[:sort_column])
      sort_direction = params[:sort_direction] || cm_model.default_sort_direction
      sort_datatype = params[:sort_datatype] || cm_model.default_sort_datatype

      records = "CmAdmin::#{@model.name}Policy::Scope".constantize.new(Current.user, @model.name.constantize).resolve if records.nil?
      filter_definition_list = filter_definitions
      records = CmAdmin::Models::Filter.filtered_data(filter_params, records, filter_definition_list)
      final_data_without_sort = records
      final_data = if sort_column.present?
                     CmAdmin::Models::Filter.sort_records(cm_model, records, sort_column, sort_direction, sort_datatype)
                   else
                     records
                   end

      filtered_result.data = {}
      filtered_result.paging = {}
      filtered_result.paging['next_page'] = true

      group_column = params[:kanban_column_name] || @current_action.kanban_attr[:column_name]
      group_record_count = final_data_without_sort.group(group_column).count

      per_page = params[:per_page] || 20
      page = params[:page] || 1
      max_page = (group_record_count.reject { |k, _v| k.nil? }.values.max.to_i / per_page.to_f).ceil
      filtered_result.paging['next_page'] = (page.to_i < max_page)
      filtered_result.column_count = group_record_count.reject { |key, _value| key.blank? }

      column_names = @model.ar_model.send(params[:kanban_column_name]&.pluralize || @current_action.kanban_attr[:column_name].pluralize).keys
      if @current_action.kanban_attr[:only].present?
        column_names &= @current_action.kanban_attr[:only]
      elsif @current_action.kanban_attr[:exclude].present?
        column_names -= @current_action.kanban_attr[:exclude]
      end
      column_names.each do |column|
        total_count = group_record_count[column]
        filtered_result.data[column] = ''
        next if page.to_i > (total_count.to_i / per_page.to_f).ceil

        _, records = pagy(final_data.send(column), items: per_page.to_i)
        filtered_result.data[column] = if is_turbo_stream
                                         records
                                       else
                                         render_to_string partial: 'cm_admin/main/kanban_card', locals: { ar_collection: records,
                                                                                                          column_name: column }
                                       end
      end
      filtered_result
    end

    def generate_nested_params(nested_table_field)
      ar_model = if nested_table_field.parent_field
                   nested_table_field.parent_field.to_s.classify.constantize
                 else
                   @model.ar_model
                 end
      reflection = ar_model.reflect_on_association(nested_table_field.field_name.to_sym)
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
      @model.additional_permitted_fields.each do |permitted_field|
        next unless permitted_field.is_a?(Hash)

        process_nested_field_attributes(permitted_field, nested_table_field, column_names)
      end
      Hash[
        "#{association_name}_attributes",
        column_names
      ]
    end

    def resource_params(params)
      columns = @model.ar_model.columns_hash.map do |_key, ar_adapter|
        ar_adapter.sql_type_metadata.sql_type.ends_with?('[]') ? Hash[ar_adapter.name, []] : ar_adapter.name.to_sym
      end
      columns += @model.ar_model.stored_attributes.values.flatten
      permittable_fields = @model.additional_permitted_fields + columns.reject { |i| CmAdmin::REJECTABLE_FIELDS.include?(i) }
      permittable_fields += attachment_fields(@model.ar_model.name.constantize)
      nested_table_fields = get_nested_table_fields(@model.available_fields[:new])
      nested_table_fields += get_nested_table_fields(@model.available_fields[:edit])
      nested_fields = nested_table_fields.uniq.map do |nested_table_field|
        generate_nested_params(nested_table_field)
      end
      permittable_fields += nested_fields
      @model.ar_model.columns.map { |col| permittable_fields << col.name.split('_cents') if col.name.include?('_cents') }
      params.require(@model.name.underscore.to_sym).permit(*permittable_fields)
    end

    def fetch_ar_object(model_object, id)
      return model_object.friendly.find(id) if model_object.respond_to?(:friendly)

      return model_object.find_by!(formatted_id: id) if id.to_s.match?(/\A[A-Z]+-\d+\z/) && model_object.column_names.include?('formatted_id')

      model_object.find(id)
    end

    def set_alert(type:, header:, message:, icon:)
      raise ArgumentError, 'Invalid alert type' unless %i[success error].include?(type)

      status = type == :success ? 'successful' : 'unsuccessful'
      alert_header = header.presence || "#{@action&.formatted_name || 'Action'} was #{status}"
      if @action.alert_type&.to_sym == :banner
        flash[:"custom_action_#{type}"] = render_alert_flash(header: alert_header, body: message, icon:)
      else
        flash_type = type == :success ? :success : :alert
        flash[flash_type] = set_flash_alert_content(header: alert_header, message:, icon:)
      end
    end

    def set_flash_alert_content(header:, message: nil, icon: nil)
      content = "<div>"
      content += "<span class='mr-2 me-2'><i class='#{icon}'></i></span>"
      content += "<span>#{header}</span>"
      content += "<div>#{message}</div>" if message.present?
      content += "</div>"
      content.html_safe
    end

    private

    def cm_index_path_for(ar_model_name)
      cm_model = CmAdmin::Model.find_by(name: ar_model_name)
      return unless cm_model

      cm_admin.send("cm_index_#{cm_model.name.underscore}_path")
    end

    def validate_selected_ids(selected_ids, redirect_url)
      referrer_params = Rack::Utils.parse_nested_query(redirect_url.query)

      index_action = CmAdmin::Models::Action.find_by(@model, name: 'index')
      records = "CmAdmin::#{@model.name}PolicyIndexScope".constantize.new(Current.user, @model.name.constantize).resolve
      records = records.includes(index_action.eager_load_associations) if index_action.eager_load_associations.present?
      records = apply_scopes(records, index_action)

      filter_params = @model.filter_params(referrer_params, action: index_action)
      records = CmAdmin::Models::Filter.filtered_data(filter_params, records, index_action.filters)

      records.where(id: selected_ids.map(&:to_i)).pluck(:id)
    end

    def set_current_request_context
      CmCurrent.user_agent = request.user_agent
      CmCurrent.ip_address = request.remote_ip
      CmCurrent.request_id = request.request_id
      CmCurrent.referrer = request.referer
      CmCurrent.request_params = request.params
    end

    def set_current_user_permission
      cm_role = Current.user.cm_role
      return unless cm_role.present?

      cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: 1.day) do
        cm_role.cm_permissions
      end
      CmCurrent.user_permissions = cm_permissions || []
    end

    def setup_filtered_records(params, records)
      records = prepare_records_with_scopes(records)
      filter_model, filter_action = setup_filter_configuration
      @applied_filter_params = filter_model.filter_params(params, action: filter_action)
      return handle_filter_redirect if should_redirect_with_filters?(params)

      filter_by(params, records, filter_params: @applied_filter_params)
    end

    def prepare_records_with_scopes(records)
      records = apply_scopes(records)
      records = records.includes(@model.eager_load_associations) if @model.eager_load_associations.present?
      records
    end

    def setup_filter_configuration
      return [@model, @current_action] unless @action.tab_action?

      setup_associated_model_filters || [@model, @current_action]
    end

    def setup_associated_model_filters
      return unless @current_action.associated_model_name.present?

      @associated_model = CmAdmin::Model.find_by(name: @current_action.associated_model_name)
      return unless @associated_model

      filter_action = determine_filter_action_for_associated_model
      @filters = filter_action.filters
      [@associated_model, filter_action]
    end

    def determine_filter_action_for_associated_model
      associated_index_action = CmAdmin::Models::Action.find_by(@associated_model, name: 'index')
      if associated_index_action&.filters.present?
        associated_index_action
      elsif @current_action.filters.present?
        @current_action
      else
        associated_index_action || @current_action
      end
    end

    def should_redirect_with_filters?(params)
      @applied_filter_params.present? &&
        params[:filters].blank? &&
        params[:clear_filters].blank? &&
        !request.xhr?
    end

    def handle_filter_redirect
      redirect_to "#{request.path}?#{{ filters: @applied_filter_params }.to_query}"
    end

    def fetch_records_for_show_or_associated_action
      if @current_action.tab_action?
        "CmAdmin::#{@model.name}PolicyShowScope".constantize.new(Current.user, @model.name.constantize).resolve
      else
        "CmAdmin::#{@model.name}Policy#{action_name.classify}Scope".constantize
                                                                   .new(Current.user, @model.name.constantize)
                                                                   .resolve
      end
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

    def authorize_with_policy(resource = nil)
      policy_class_name = "CmAdmin::#{controller_name.classify}Policy"
      policy_class = policy_class_name.safe_constantize
      return unless policy_class

      authorize(resource || @model.ar_model, policy_class:)
    end

    def filter_definitions
      if @associated_model.present?
        # For nested/associated routes, always use the associated model's index filters
        associated_index_action = CmAdmin::Models::Action.find_by(@associated_model, name: 'index')
        associated_index_action&.filters || []
      else
        @current_action&.filters || []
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
                       controller_name = route_params[:controller].split('/').last
                       controller_name.classify.safe_constantize
                     end

      [parent_id, parent_model]
    end

    def set_parent_association_from_drawer
      return unless params[:from_field_id].present?

      parent_id, parent_model_from_referer = extract_parent_id_from_referer
      return unless parent_id.present?

      field_id = params[:from_field_id].to_s
      begin
        reflections = @ar_object.class.reflect_on_all_associations(:belongs_to)

        reflection = reflections.find { |r| field_id.include?(r.foreign_key.to_s) } ||
                     reflections.find { |r| field_id.include?(r.name.to_s) }

        return unless reflection

        if reflection.polymorphic?
          return unless parent_model_from_referer

          parent_record = parent_model_from_referer.find_by(id: parent_id)
          return unless parent_record

          foreign_type = reflection.foreign_type || "#{reflection.name}_type"
          foreign_key = reflection.foreign_key

          if @ar_object.respond_to?("#{foreign_type}=") && @ar_object.respond_to?("#{foreign_key}=")
            @ar_object.public_send("#{foreign_type}=", parent_record.class.name)
            @ar_object.public_send("#{foreign_key}=", parent_record.id)
          end
        else
          parent_model = reflection.klass
          parent_record = parent_model.find_by(id: parent_id)
          return unless parent_record

          if @ar_object.respond_to?("#{reflection.name}=")
            @ar_object.public_send("#{reflection.name}=", parent_record)
          elsif @ar_object.respond_to?("#{reflection.foreign_key}=")
            @ar_object.public_send("#{reflection.foreign_key}=", parent_record.id)
          end
        end
      rescue NameError, ActiveRecord::RecordNotFound => e
        Rails.logger.error("Failed to set parent association from drawer: #{field_id} - #{e.message}")
      end
    end

    def respond_for_custom_method(format, params)
      return unless %i[custom tab].include?(@action.action_type)

      if @action.child_records
        respond_with_child_records(format)
      elsif @action.display_type == :page
        respond_with_page(format)
      elsif @action.display_type == :form_page
        respond_with_form_page(format)
      else
        respond_with_code_block(format, params)
      end
    end

    def respond_with_child_records(format)
      if turbo_frame_request? || request.xhr?
        format.html { render partial: '/cm_admin/main/associated_table' }
      else
        format.html { render @action.layout }
      end
    end

    def respond_with_page(format)
      @action.parent == 'index' ? @ar_object.data : @ar_object
      format.html { render @action.partial, layout: @action.layout || 'cm_admin' }
    end

    def respond_with_form_page(format)
      @action.parent == 'index' ? @ar_object.data : @ar_object
      @action.parent_path = if @action.parent == 'index'
                              cm_admin.send("cm_index_#{@action.model_name.underscore}_path", nil)
                            else
                              cm_admin.send("cm_#{@action.parent}_#{@action.model_name.underscore}_path",
                                            @ar_object.id)
                            end
      format.html { render '/cm_admin/main/new' }
    end

    def respond_with_code_block(format, params)
      response_object = @action.code_block.call(@response_object)

      return format.json { render json: response_object } if response_object.is_a?(Hash) || response_object.is_a?(Array)

      return respond_for_success_custom_method_block(format, params, response_object) if response_object.errors.empty?

      parent_action = ::CmAdmin::Models::CustomAction.find_by(@model, name: @action.parent)
      if parent_action&.display_type == :form_page
        respond_for_failure_custom_method_form_page(format, response_object)
      else
        respond_for_failure_custom_method(format, params, response_object)
      end
    rescue StandardError => e
      handle_and_respond_for_custom_method_errors(format, params, e)
    end

    def respond_for_success_custom_method_block(format, params, response_object)
      redirection_url = if @action.redirect_to.present?
                          build_custom_method_redirection_url(response_object)
                        elsif @action.parent.present?
                          CmAdmin::Models::CustomAction.find_by(@model, name: @action.parent).parent_path
                        end
      show_path = if cm_admin.respond_to?("cm_show_#{@model.name.underscore}_path")
                    cm_admin.send("cm_show_#{@model.name.underscore}_path", response_object.id)
                  end
      redirect_url = @current_action.redirection_url.presence ||
                     @action.redirection_url.presence ||
                     redirection_url.presence ||
                     request.referrer ||
                     show_path
      success_alert = @action.success_message.call(@ar_object).presence
      set_alert(
        type: :success,
        header: success_alert&.dig(:header),
        message: success_alert&.dig(:body),
        icon: success_alert&.dig(:icon) || 'fa fa-check-circle'
      )
      row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ''
      format.html { redirect_to "#{redirect_url}#{row_anchor}" }
      format.json { render json: { status: 'success', redirect_url: "#{redirect_url}#{row_anchor}" } }
    end

    def respond_for_failure_custom_method_form_page(format, response_object)
      @ar_object.errors.add(:base, response_object.errors.full_messages.join(', '))
      format.html { render "/cm_admin/main/new" }
      format.json do
        render json: { status: 'error', message: response_object.errors.full_messages.join(', ') },
               status: :unprocessable_entity
      end
    end

    def respond_for_failure_custom_method(format, params, response_object)
      error_messages = response_object.errors.full_messages.map { |error_message| "<li>#{error_message}</li>" }.join
      error_alert = @action.error_message.call(@ar_object, response_object.errors).presence
      row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ''
      set_alert(
        type: :error,
        header: error_alert&.dig(:header),
        message: error_alert&.dig(:body) || "<ul>#{error_messages}</ul>",
        icon: error_alert&.dig(:icon) || 'fa-solid fa-circle-xmark'
      )
      format.html { redirect_to "#{request.referrer}#{row_anchor}" }
      format.json do
        render json: { status: 'error', message: error_alert&.dig(:body) || "<ul>#{error_messages}</ul>" },
               status: :unprocessable_entity
      end
    end

    def build_custom_method_redirection_url(response_object)
      redirect_to = @action.redirect_to.call(@ar_object)
      CmAdmin::Engine.mount_path +
        "/#{@model.ar_model.model_name.route_key}/" +
        redirect_to&.gsub(':id', response_object&.id.to_s)
                   &.gsub(':parent_id', @ar_object&.id.to_s)
    end

    def handle_and_respond_for_custom_method_errors(format, params, err)
      error_alert = @action.error_message.call(@ar_object, err).presence
      error_msg = error_alert&.dig(:body) || err.message
      format.html do
        set_alert(
          type: :error,
          header: error_alert&.dig(:header),
          message: "<ul><li>#{error_msg}</li></ul>",
          icon: error_alert&.dig(:icon) || 'fa-solid fa-circle-xmark'
        )
        row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ''
        redirect_to "#{request.referrer}#{row_anchor}"
      end
      format.json do
        render json: { status: 'error', message: error_msg }, status: :unprocessable_entity
      end
    end
  end
end
