module CmAdmin
  module ApplicationHelper
    include RouteHelper
    include BreadcrumbChainHelper
    include EnvironmentHelper
    include SupportTicketHelper
    include CmEmailLogHelper
    include CmWebhookEventHelper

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

      model_name = recognized_path[:controller].split("/").last.singularize.classify
      action_name = action(recognized_path[:action])
      @policy_model = CmAdmin::Model.find_by(name: model_name)
      CmAdmin::Authorization.allowed?(@policy_model&.name, @policy_model&.ar_model, action_name)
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
      return unless invalid_rows.present?

      content_tag(:table, class: "cm-error-table") do
        concat error_header
        concat error_items(invalid_rows)
      end
    end

    def error_header
      content_tag :thead do
        content_tag :tr do
          concat content_tag(:th, "Row Number")
          concat content_tag(:th, "Error")
        end
      end
    end

    def error_items(invalid_rows)
      content_tag :tbody do
        invalid_rows.each do |row_item|
          concat format_error_item(row_item)
        end
      end
    end

    def format_error_item(row_item)
      content_tag :tr do
        concat content_tag(:td, row_item[0])
        concat content_tag(:td, format_error(row_item[2]))
      end
    end

    def format_error(errors)
      content_tag :div do
        if errors.is_a?(String)
          concat content_tag(:div, errors)
        else
          errors.each do |error|
            message = error[1].instance_of?(Array) ? error[1].join(", ") : error[1]
            concat content_tag(:div, "#{error[0].titleize} - #{message}")
          end
        end
      end
    end

    def history_whodunnit_users(versions)
      user_ids = versions.filter_map(&:whodunnit).uniq
      CmAdmin.config.user_class.where(id: user_ids).index_by { |user| user.id.to_s }
    end

    def preload_history_items(versions)
      ActiveRecord::Associations::Preloader.new(records: versions, associations: :item).call
      versions
    end

    def format_history_values(ar_object, key, value)
      if value.is_a?(ActiveSupport::TimeWithZone)
        local_time(value, "%B %d, %Y, %I:%M %p %Z")
      elsif boolean_or_enum?(ar_object, key, value)
        value.to_s.titleize
      elsif association_key?(ar_object, key)
        format_association_label(ar_object, key, value)
      else
        value.presence || "-"
      end
    end

    def history_action_label(version)
      action_type = version.action_type.to_s.delete_suffix(CmAdmin::Mcp::AUDIT_MARKER)
      return if action_type.blank? || action_type == "default"

      cm_model = CmAdmin::Model.find_by(name: version.item_type)
      action_name = version.action_name&.humanize
      if cm_model
        action = CmAdmin::Models::Action.find_by(cm_model, name: version.action_name)
        action_name = action.formatted_name if action&.display_name.present?
      end

      {label: action_name, type_label: history_action_type_label(action_type)}
    end

    def history_action_type_label(action_type)
      case action_type.to_s
      when "custom" then "Custom Action"
      when "bulk_action" then "Bulk Action"
      when "tab" then "Tab Action"
      else action_type.to_s.titleize
      end
    end

    def is_show_action_available(model, ar_object)
      cm_action = model && CmAdmin::Models::Action.find_by(model, name: "show")
      model_name = model&.name.presence || @associated_model&.name.presence || @model.name
      CmAdmin::Authorization.display_action?(model_name, cm_action, ar_object)
    rescue
      false
    end

    def actions_filter(model, record, action_type, missing: :deny)
      model.available_actions.select do |action|
        action.action_type == action_type && CmAdmin::Authorization.allowed?(model.name, record, action.name, missing:)
      end
    end

    def cm_breadcrumb(model, params, ar_object)
      links = []
      begin
        model_name = model.name.underscore
        model_plural = model.formatted_name.pluralize
        model_key = model.available_actions.find { |a| a.name == "show" }&.page_title

        show_path = if %i[custom tab].include?(model.current_action.action_type) &&
            model.current_action.layout_type != "cm_association_index"
          model.current_action.path
        else
          ct_path(:show, model_name, params[:id])
        end

        bc_chain = normalize_cm_bc(params[:cm_bc])

        if bc_chain.present?
          bc_chain.each_with_index do |entry, idx|
            bc_model = entry["model"] || entry[:model]
            bc_id = entry["id"] || entry[:id]
            bc_assoc = entry["associated"] || entry[:associated]
            bc_parent = CmAdmin::Model.find_by(name: bc_model.classify)
            bc_plural = bc_parent&.model_name&.pluralize || bc_model.pluralize
            bc_obj = fetch_model_record(bc_model.classify.safe_constantize, bc_id)
            bc_show_key = bc_parent&.available_actions&.find { |a| a.name == "show" }&.page_title

            partial_chain = bc_chain[0...idx]

            prev_assoc = (idx > 0) ? (bc_chain[idx - 1]["associated"] || bc_chain[idx - 1][:associated]) : nil
            skip_index = prev_assoc.present? && prev_assoc.pluralize == bc_model.pluralize

            links << {text: "#{bc_plural} /", path: ct_path(:index, bc_model, view_type: params[:view_type])} unless skip_index

            bc_title = bc_id.to_s.titleize
            if bc_obj && bc_show_key.is_a?(Symbol)
              bc_title = begin
                bc_obj.send(bc_show_key)
              rescue
                bc_id.to_s
              end
            end
            bc_show_path = ct_path(:show, bc_model, bc_id, view_type: params[:view_type])
            bc_show_path = append_cm_bc_to_url(bc_show_path, partial_chain) if partial_chain.present?
            links << {text: "#{bc_title} /", path: bc_show_path}

            next unless bc_assoc.present?

            association_name = if cm_admin.respond_to?(:"cm_#{bc_assoc.pluralize}_#{bc_model}_path")
              bc_assoc.pluralize
            else
              bc_assoc
            end
            path = ct_path(association_name, bc_model, bc_id, view_type: params[:view_type])
            path = append_cm_bc_to_url(path, partial_chain) if partial_chain.present?
            links << {text: "#{bc_assoc.titleize} /", path: path}
          end

          show_path = ct_path(:show, model_name, params[:id], cm_bc: bc_chain)
        else
          links << {text: "#{model_plural} /", path: ct_path(:index, model_name, view_type: params[:view_type])}
        end

        title_text = params[:id].to_s.titleize
        if ar_object.present? && model_key.is_a?(Symbol)
          title_text = begin
            ar_object.send(model_key)
          rescue
            params[:id].to_s.titleize
          end
        end
        links << {text: title_text, path: show_path}
      rescue => e
        CmAdmin.report_error(e)
        links = []
        links << {text: "#{model_plural} /", path: ct_path(:index, model_name)}
        links << {text: params[:id].to_s.titleize.to_s, path: show_path} if show_path.present?
      end

      links
    end

    def render_alert_flash(header:, body:, icon:)
      render_to_string(
        CmAdmin::UI::Alert::Component.new(header:, body:, icon:, wrapper: false),
        formats: [:html],
        layout: false
      )
    end

    def link_to_associated_model(record, _field_name)
      return unless record.respond_to?(:associated_model_id) && record.associated_model_id.present?

      associated_klass = record.associated_model_name.to_s.classify.safe_constantize
      associated_record = associated_klass && fetch_model_record(associated_klass, record.associated_model_id)
      cm_model = associated_klass && CmAdmin::Model.find_by(name: associated_klass.name)
      return record.associated_model_id.to_s unless associated_record &&
        is_show_action_available(cm_model, associated_record)

      content_tag :a, href: ct_path(:show, record.associated_model_name, record.associated_model_id) do
        record.associated_model_id.to_s
      end
    end

    def email_safe_html(content)
      html = content.body.to_s
      html = html.gsub(/<img\b(?=[^>]*\bstyle=)/i) { |m| m.sub(/\bstyle="/, 'style="max-width:100%;height:auto;display:block;') }
      html = html.gsub(/<img\b(?![^>]*\bstyle=)/i, '<img style="max-width:100%;height:auto;display:block;"')
      html.html_safe
    end

    def comment_content_with_downloads(content)
      return content if content.blank?

      transform_rich_text_attachments(content) do |blob, attachment_tag, attachment_content|
        next render_video_player(blob) if blob.video?

        filename_match = attachment_tag.match(/filename="([^"]+)"/)
        filesize_match = attachment_tag.match(/filesize="(\d+)"/)

        filename = filename_match ? filename_match[1] : blob.filename
        filesize = filesize_match ? filesize_match[1].to_i : blob.byte_size

        download_url = blob.url(disposition: :attachment)

        attachment_content.gsub(%r{<figcaption[^>]*>.*?</figcaption>}m) do |_figcaption_tag|
          content_tag(:figcaption, class: "attachment__caption") do
            content_tag(:div, class: "attachment__info") do
              concat(
                link_to(download_url, class: "attachment__name", title: "Download #{filename}") do
                  filename
                end
              )
              concat(
                link_to(download_url, class: "attachment__download", title: "Download #{filename}") do
                  content_tag(:i, "", class: "fa-solid fa-download")
                end
              )
              concat(content_tag(:span, number_to_human_size(filesize), class: "attachment__size"))
            end
          end
        end
      end
    end

    def rich_text_content_with_video_player(content)
      return content if content.blank?

      transform_rich_text_attachments(content) do |blob, _attachment_tag, attachment_content|
        blob.video? ? render_video_player(blob) : attachment_content
      end
    end

    def render_video_player(blob)
      render CmAdmin::UI::VideoPlayer::Component.new(blob:)
    end

    private

    def transform_rich_text_attachments(content)
      content.to_s.gsub(%r{<action-text-attachment([^>]*)>(.*?)</action-text-attachment>}m) do |attachment_tag|
        attachment_attrs = ::Regexp.last_match(1)
        attachment_content = ::Regexp.last_match(2)

        sgid = attachment_tag[/sgid="([^"]+)"/, 1]
        blob = sgid && extract_blob_from_sgid(sgid)
        next attachment_tag unless blob

        "<action-text-attachment#{attachment_attrs}>#{yield(blob, attachment_tag, attachment_content)}</action-text-attachment>"
      end.html_safe
    end

    def extract_blob_from_sgid(sgid)
      attachable = ActionText::Attachable.from_attachable_sgid(sgid)
      attachable if attachable.is_a?(ActiveStorage::Blob)
    rescue => e
      Rails.logger.debug "Error extracting blob from sgid: #{e.message}"
      nil
    end

    def boolean_or_enum?(model, key, value)
      value.in?([true, false]) || model.class.defined_enums.key?(key)
    end

    def association_key?(model, key)
      return false unless key.end_with?("_id") || key == "id"

      association_name = key.delete_suffix("_id").presence || key
      model.respond_to?(key) && model.respond_to?(association_name)
    end

    def format_association_label(model, key, value)
      return "-" if value.blank?

      association_name = key.delete_suffix("_id").presence || key

      association_reflection = model.class.reflect_on_association(association_name)
      return value.to_s if association_reflection.nil?

      association_class = association_reflection.class_name.safe_constantize
      return value.to_s if association_class.nil?

      @_association_label_cache ||= {}
      cache_key = [association_class.name, value.to_s]
      return @_association_label_cache[cache_key] if @_association_label_cache.key?(cache_key)

      historical_record = association_class.find_by(id: value)
      @_association_label_cache[cache_key] =
        historical_record.present? ? (find_display_label(historical_record) || fallback_label(historical_record)) : value.to_s
    end

    def display_name(ar_model)
      find_display_label(ar_model) || fallback_label(ar_model)
    end

    def find_display_label(ar_model)
      DISPLAY_NAME_KEYS.lazy.filter_map { |method| ar_model.try(method) }.first.presence
    end

    def fallback_label(ar_model)
      "#{ar_model.class.name.titleize} - #{ar_model.id}"
    end

    def fetch_model_record(model_object, id)
      return model_object.friendly.find(id) if model_object.respond_to?(:friendly)

      model_object.find(id)
    rescue
      nil
    end
  end
end
