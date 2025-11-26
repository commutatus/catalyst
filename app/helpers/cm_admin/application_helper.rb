module CmAdmin
  module ApplicationHelper
    include EnvironmentHelper
    # Allow if policy is not defined.
    def has_valid_policy(ar_object, action_name)
      if ar_object.instance_of?(OpenStruct) && ar_object&.parent_record.present? && ar_object&.associated_model.present?
        policy_object = ar_object.parent_record
        associated_model = ar_object.associated_model

        policy_instance = "CmAdmin::#{associated_model}Policy".constantize.new(:cm_admin, policy_object)

        return true unless policy_instance.methods.include?(:"#{action_name}?")

        policy_instance.send(:"#{action_name}?")
      else
        policy_object = ar_object.instance_of?(OpenStruct) ? @model.name.classify.constantize : ar_object

        return true unless policy([:cm_admin, policy_object]).methods.include?(:"#{action_name}?")

        policy([:cm_admin, policy_object]).send(:"#{action_name}?")
      end
    end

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

    def format_history_values(model, key, value)
      if value.instance_of?(ActiveSupport::TimeWithZone)
        local_time(value, "%B %d, %Y, %I:%M %p %Z")
      elsif [true, false].include?(value) || model.class.defined_enums.key?(key)
        value.to_s.titleize
      else
        value.presence || '-'
      end
    end

    def is_show_action_available(model, ar_object)

      model &&
      model.available_actions.map(&:name).include?('show') &&
      has_valid_policy(ar_object, 'show')
    end

    def actions_filter(model, ar_object, action_type)
      model.available_actions.select { |action| action.action_type == action_type && has_valid_policy(ar_object, action.name) }
    end

    def system_info
      {
        app: {
          ruby: RUBY_VERSION,
          rails: Rails.version,
          environment: Rails.env,
          rack: Rack.release,
          cm_admin: { name: 'cm-admin', version: CmAdmin::VERSION }
        },
        server: {
          software: request.env['SERVER_SOFTWARE'] || 'Unknown',
          hostname: `hostname`.strip,
          os: `uname -s`.strip,
          os_version: `uname -r`.strip,
          ip_address: request.remote_ip
        },
        system: {
          architecture: `uname -m`.strip,
          cpu_cores: Etc.nprocessors,
          user: Etc.getlogin
        }
      }
    end
    
    def browser_info
      ua = request.user_agent

      browser_name = 
        if ua =~ /Edge/ then 'Edge'
        elsif ua =~ /Chrome/ then 'Chrome'
        elsif ua =~ /Firefox/ then 'Firefox'
        elsif ua =~ /Safari/ then 'Safari'
        elsif ua =~ /MSIE|Trident/ then 'Internet Explorer'
        else 'Unknown'
        end

      browser_version = 
        ua[/#{browser_name == 'Internet Explorer' ? 'MSIE ([\\d.]+)|rv:([\\d.]+)' : 
                browser_name == 'Safari' ? 'Version/([\\d.]+)' : 
                "#{browser_name}/([\\d.]+)"}/, 1] || 'Unknown'

      platform = %w[Windows Macintosh Linux Android iPhone iPad].find { |p| ua =~ /#{p}/i } || 'Unknown'
      platform = 'iOS' if %w[iPhone iPad].include?(platform)
      platform = 'Mac' if platform == 'Macintosh'

      
      {
        name: browser_name,
        version: browser_version,
        platform: platform
      }
    end
    
    def cm_breadcrumb(model, params, ar_object)
      links = []
      begin
        model_name   = model.name.underscore
        model_plural = model.model_name.titleize.pluralize
        model_key    = model.available_actions.find { |a| a.name == "show" }&.page_title

        show_path = if %i[custom tab].include?(model.current_action.action_type) && model.current_action.layout_type != 'cm_association_index'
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
          bc_obj       = bc_model.classify.safe_constantize&.find_by(id: bc_id)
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

          unless bc_assoc.pluralize == model_name.pluralize
            links << { text: "#{bc_assoc.titleize} /", path: cm_admin.send("cm_#{bc_assoc.pluralize}_#{bc_model}_path", bc_id, view_type: params[:view_type]) }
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
  end
end
