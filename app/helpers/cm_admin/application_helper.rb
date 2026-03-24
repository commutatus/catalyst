module CmAdmin
  module ApplicationHelper
    include EnvironmentHelper
    # Allow if policy is not defined.
    DISPLAY_NAME_KEYS = %i[cm_display_name name].freeze

    def cm_recognize_path(path_helper)
      http_methods = %i[get post patch delete put options]
      cm_admin_path = cm_admin.send(path_helper)
      http_methods.each do |method|
        recognized_path = Rails.application.routes.recognize_path(cm_admin_path, method: method)
        return recognized_path if recognized_path.present?
      rescue ActionController::RoutingError
        next
      end
    end

    def validate_cm_path_policy(path_helper)
      recognized_path = cm_recognize_path(path_helper)

      model_name = recognized_path[:controller].split('/').last.singularize.classify
      action_name = action(recognized_path[:action])
      @policy_model = CmAdmin::Model.find_by(name: model_name)
      policy([:cm_admin, @policy_model&.name&.constantize]).send("#{action_name}?")
    end

    def action(action_name)
      case action_name.to_sym
      when :update
        :edit
      when :create
        :new
      when :import_form
        :import
      else
        action_name.to_sym
      end
    end

    def formatted_error_message(model_name, field_name)
      invalid_rows = model_name.send(field_name)
      if invalid_rows.present?
        content_tag(:div) do
          concat error_header
          concat error_items(invalid_rows)
        end
      end
    end

    def error_header
      content_tag :div, class: 'card-info' do
        concat content_tag(:div, "Row number", class: 'card-info__label')
        concat content_tag(:div, "Error")
      end
    end

    def error_items(invalid_rows)
      content_tag :div do
        invalid_rows.each do |row_item|
          concat format_error_item(row_item)
        end
      end
    end

    def format_error_item(row_item)
      content_tag :div, class: 'info-point' do
        concat content_tag(:div, row_item[0], class: 'card-info__label')
        concat format_error(row_item[2])
      end
    end

    def format_error(errors)
      content_tag :div do
        errors.each do |error|
          message = error[1].instance_of?(Array) ? error[1].join(', ') : error[1]
          concat content_tag(:div, error[0].titleize + '-' + message)
        end
      end
    end

    def format_history_values(ar_object, key, value)
      if value.is_a?(ActiveSupport::TimeWithZone)
        local_time(value, "%B %d, %Y, %I:%M %p %Z")
      elsif boolean_or_enum?(ar_object, key, value)
        value.to_s.titleize
      elsif association_key?(ar_object, key)
        format_association_label(ar_object, key, value)
      else
        value.presence || '-'
      end
    end

    def format_history_column_name(key)
      if key.end_with?('_ids')
        key.delete_suffix('_ids').titleize
      elsif key.end_with?('_id')
        key.delete_suffix('_id').titleize
      else
        key.titleize
      end
    end
    
    def is_show_action_available(model, ar_object)
      model && model.available_actions.map(&:name).include?('show') && has_valid_policy(ar_object, 'show')
    end

    def actions_filter(model, ar_object, action_type)
      model.available_actions.select { |action| action.action_type == action_type && has_valid_policy(ar_object, action.name) }
    end

    def cm_breadcrumb(model, params, ar_object)
      links = []
      begin
        model_name   = model.name.underscore
        model_plural = model.formatted_name.pluralize
        model_key    = model.available_actions.find { |a| a.name == "show" }&.page_title

        show_path = if %i[custom tab].include?(model.current_action.action_type) &&
                       model.current_action.layout_type != 'cm_association_index'
                      model.current_action.path
                    else
                      cm_admin.send("cm_show_#{model_name}_path", params[:id])
                    end

        if params[:cm_bc].present? && %i[model id associated].all? { |k| params[:cm_bc][k].present? }
          bc_model     = params.dig(:cm_bc, :model)
          bc_id        = params.dig(:cm_bc, :id)
          bc_assoc     = params.dig(:cm_bc, :associated)
          bc_parent    = CmAdmin::Model.find_by(name: bc_model.classify)
          bc_plural    = bc_parent&.model_name&.pluralize || bc_model.pluralize
          bc_obj       = fetch_model_record(bc_model.classify.safe_constantize, bc_id)
          bc_show_key  = bc_parent&.available_actions&.find { |a| a.name == "show" }&.page_title

          links << { text: "#{bc_plural} /", path: cm_admin.send("cm_index_#{bc_model}_path", view_type: params[:view_type]) }

          bc_title = bc_id.to_s.titleize
          if bc_obj && bc_show_key.is_a?(Symbol)
            bc_title = begin
              bc_obj.send(bc_show_key)
            rescue StandardError
              bc_id.to_s
            end
          end
          links << { text: "#{bc_title} /", path: cm_admin.send("cm_show_#{bc_model}_path", bc_id, view_type: params[:view_type]) }

          if bc_assoc.pluralize != model_name.pluralize
            association_name = if cm_admin.respond_to?("cm_#{bc_assoc.pluralize}_#{bc_model}_path")
                                 bc_assoc.pluralize
                               else
                                 bc_assoc
                               end
            path = cm_admin.send("cm_#{association_name}_#{bc_model}_path", bc_id, view_type: params[:view_type])
            links << { text: "#{bc_assoc.titleize} /", path: path }
          end

          show_path = cm_admin.send("cm_show_#{model_name}_path", params[:id], cm_bc: { model: bc_model, id: bc_id, associated: bc_assoc })
        else
          links << { text: "#{model_plural} /", path: cm_admin.send("cm_index_#{model_name}_path", view_type: params[:view_type]) }
        end

        title_text = params[:id].to_s.titleize
        if ar_object.present? && model_key.is_a?(Symbol)
          title_text = begin
            ar_object.send(model_key)
          rescue StandardError
            params[:id].to_s.titleize
          end
        end
        links << { text: title_text, path: show_path }
      rescue StandardError => e
        Airbrake.notify(e)
        links = []
        links << { text: "#{model_plural} /", path: cm_admin.send("cm_index_#{model_name}_path") }
        links << { text: params[:id].to_s.titleize.to_s, path: show_path } if show_path.present?
      end

      links
    end

    def render_alert_flash(header:, body:, icon:)
      alert = CmAdmin::Models::Alert.new(header:, body:)
      render_to_string(
        partial: 'cm_admin/main/alert_banner',
        locals: { alert:, icon_class: icon, alert_wrapper: true }
      )
    end

    def link_to_associated_model(record, _field_name)
      if record.respond_to?(:associated_model_id) && record.associated_model_id.present?
        content_tag :a, href: cm_admin.send("cm_show_#{record.associated_model_name.underscore}_path", record.associated_model_id) do
          record.associated_model_id.to_s
        end
      end
    end

    private

    def boolean_or_enum?(model, key, value)
      value.in?([true, false]) || model.class.defined_enums.key?(key)
    end

    def association_key?(model, key)
      return false unless key.match?(/_id$|_ids$|id$/)

      association_name = key.delete_suffix('_id').delete_suffix('_ids').pluralize(key.end_with?('_ids'))
      model.respond_to?(key) && model.respond_to?(association_name)
    end

    def format_association_label(model, key, value)
      return '-' if value.blank?
      return value.to_s unless key.is_a?(String)

      association_name = key.delete_suffix('_id').delete_suffix('_ids').pluralize(key.end_with?('_ids'))
      return format_array_association_label(model, association_name, value) if value.is_a?(Array) || key.end_with?('_ids')

      association_reflection = model.class.reflect_on_association(association_name)
      return value.to_s if association_reflection.nil?

      association_class = association_reflection.class_name.safe_constantize
      return value.to_s if association_class.nil?

      historical_record = association_class.find_by(id: value)
      return value.to_s if historical_record.nil?

      find_display_label(historical_record) || fallback_label(historical_record)
    end

    def format_array_association_label(model, association_name, ids)
      id_array = ids.is_a?(Array) ? ids.compact : [ids].compact
      association_class = model.class.reflect_on_association(association_name)&.class_name&.safe_constantize

      if association_class.respond_to?(:where)
        records = association_class.where(id: id_array)
        if records.any?
          records.map { |record| find_display_label(record) || fallback_label(record) }.join(', ')
        else
          id_array.join(', ')
        end
      else
        id_array.join(', ')
      end
    end

    def display_name(ar_model)
      find_display_label(ar_model) || fallback_label(ar_model)
    end

    def find_display_label(ar_model)
      DISPLAY_NAME_KEYS.lazy.filter_map { |method| ar_model.try(method) }.first.presence
    end

    def fallback_label(ar_model)
      "#{ar_model.class.name.titleize} ##{ar_model.id}"
    end

    def fetch_model_record(model_object, id)
      return model_object.friendly.find(id) if model_object.respond_to?(:friendly)

      model_object.find(id)
    rescue StandardError
      nil
    end
  end
end
