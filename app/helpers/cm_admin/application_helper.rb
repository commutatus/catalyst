module CmAdmin
  module ApplicationHelper
    include EnvironmentHelper
    include SupportTicketHelper
    include CmEmailLogHelper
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
        content_tag(:table, class: 'cm-error-table') do
          concat error_header
          concat error_items(invalid_rows)
        end
      end
    end

    def error_header
      content_tag :thead do
        content_tag :tr do
          concat content_tag(:th, 'Row Number')
          concat content_tag(:th, 'Error')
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
            message = error[1].instance_of?(Array) ? error[1].join(', ') : error[1]
            concat content_tag(:div, "#{error[0].titleize} - #{message}")
          end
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
        formats: [:html],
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

    def email_safe_html(content)
      html = action_text_source_html(content)
      html = normalize_email_images(html)

      html = replace_action_text_attachments(html) do |attachment_tag|
        render_email_attachment(attachment_tag) || attachment_tag
      end

      html.html_safe
    end

    def comment_content_with_downloads(content)
      return content if content.blank?

      html = content.to_s

      html = replace_action_text_attachments(html) do |attachment_tag|
        render_attachment_with_downloads(attachment_tag) || attachment_tag
      end

      html.html_safe
    end

    private

    def action_text_source_html(content)
      return content.to_s if content.blank?

      body = content.try(:body)
      body.respond_to?(:to_html) ? body.to_html : content.to_s
    end

    def normalize_email_images(html)
      html = html.gsub(/<img\b(?=[^>]*\bstyle=)/i) { |match| match.sub(/\bstyle="/, 'style="max-width:100%;height:auto;display:block;') }
      html.gsub(/<img\b(?![^>]*\bstyle=)/i, '<img style="max-width:100%;height:auto;display:block;"')
    end

    def replace_action_text_attachments(html, &)
      html.gsub(%r{<action-text-attachment[^>]*>.*?</action-text-attachment>}m, &)
    end

    def render_email_attachment(attachment_tag)
      attachable = extract_attachable_from_attachment(attachment_tag)
      return if attachable.blank?

      return "<span>@#{ERB::Util.html_escape(display_name(attachable))}</span>" unless attachable.is_a?(ActiveStorage::Blob)

      blob = attachable
      filename = attachment_filename(attachment_tag, blob)
      filesize = blob.byte_size
      download_url = Rails.application.routes.url_helpers.rails_blob_url(blob, disposition: 'attachment')
      preview_html = email_attachment_preview_html(blob, download_url)
      figure_classes = "attachment attachment--#{blob.representable? ? 'preview' : 'file'} attachment--#{blob.filename.extension}"

      content_tag(:div, class: 'lexxy-attachment') do
        content_tag(:figure, class: figure_classes) do
          concat(preview_html.to_s.html_safe)
          concat(
            content_tag(:figcaption, class: 'attachment__caption', style: 'padding: 8px 12px;') do
              content_tag(:div, class: 'attachment__info',
                                style: 'display:flex;align-items:center;gap:8px;flex-wrap:wrap;') do
                concat(
                  link_to(download_url,
                          class: 'attachment__name',
                          style: 'color:#0d6efd;text-decoration:none;font-weight:500;',
                          title: "Download #{filename}") { filename }
                )
                # Email clients do not load external fonts or stylesheets, so FontAwesome
                # class-based icons (e.g. fa-solid fa-download) render as invisible elements.
                # An inline SVG using the exact fa-solid fa-download path (FA6, viewBox 0 0 512 512)
                # is used instead so the icon renders correctly in all email clients.
                concat(
                  link_to(download_url,
                          class: 'attachment__download',
                          style: 'color:#6c757d;font-size:12px;padding:4px 6px;text-decoration:none;',
                          title: "Download #{filename}") do
                    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="14" height="14" fill="#6c757d" style="vertical-align:middle;"><path d="M288 32c0-17.7-14.3-32-32-32s-32 14.3-32 32l0 242.7-73.4-73.4c-12.5-12.5-32.8-12.5-45.3 0s-12.5 32.8 0 45.3l128 128c12.5 12.5 32.8 12.5 45.3 0l128-128c12.5-12.5 12.5-32.8 0-45.3s-32.8-12.5-45.3 0L288 274.7 288 32zM64 352c-35.3 0-64 28.7-64 64l0 32c0 35.3 28.7 64 64 64l384 0c35.3 0 64-28.7 64-64l0-32c0-35.3-28.7-64-64-64l-101.5 0-45.3 45.3c-25 25-65.5 25-90.5 0L165.5 352 64 352zm368 56a24 24 0 1 1 0 48 24 24 0 1 1 0-48z"/></svg>'.html_safe
                  end
                )
                # Inline style required: email clients strip external stylesheets, so the
                # attachment__size CSS class would not apply, leaving the text full-size and black.
                concat(content_tag(:span, number_to_human_size(filesize), class: 'attachment__size',
                                         style: 'color:#6c757d;font-size:12px;'))
              end
            end
          )
        end
      end
    end

    def email_attachment_preview_html(blob, download_url)
      preview_url = email_attachment_preview_url(blob)
      return '' if preview_url.blank?

      "<a href=\"#{download_url}\" title=\"Download #{ERB::Util.html_escape(blob.filename.to_s)}\">" \
        "<img src=\"#{preview_url}\" alt=\"#{ERB::Util.html_escape(blob.filename.to_s)}\" style=\"max-width:100%;height:auto;display:block;\">" \
        "</a>"
    end

    def email_attachment_preview_url(blob)
      if blob.image?
        Rails.application.routes.url_helpers.rails_blob_url(blob)
      elsif blob.representable?
        representation = blob.representation(resize_to_limit: [1024, 768]).processed
        Rails.application.routes.url_helpers.rails_representation_url(representation)
      end
    rescue StandardError => e
      Rails.logger.debug "Error generating email attachment preview URL: #{e.message}"
      nil
    end

    def render_attachment_with_downloads(attachment_tag)
      attachment_match = attachment_tag.match(%r{<action-text-attachment([^>]*)>(.*?)</action-text-attachment>}m)
      return if attachment_match.blank?

      attachment_attrs = attachment_match[1]
      attachment_content = attachment_match[2]
      blob = extract_blob_from_attachment(attachment_tag)
      return if blob.blank?

      filename = attachment_filename(attachment_tag, blob)
      filesize_match = attachment_tag.match(/filesize="(\d+)"/)
      filesize = filesize_match ? filesize_match[1].to_i : blob.byte_size
      download_url = Rails.application.routes.url_helpers.rails_blob_path(blob, disposition: 'attachment')

      figcaption_html = content_tag(:figcaption, class: 'attachment__caption') do
        content_tag(:div, class: 'attachment__info') do
          concat(
            link_to(download_url,
                    class: 'attachment__name',
                    title: "Download #{filename}") { filename }
          )
          concat(
            link_to(download_url,
                    class: 'attachment__download',
                    title: "Download #{filename}") { content_tag(:i, '', class: 'fa-solid fa-download') }
          )
          concat(content_tag(:span, number_to_human_size(filesize), class: 'attachment__size'))
        end
      end

      modified_content = attachment_content.gsub(%r{<figcaption[^>]*>.*?</figcaption>}m, figcaption_html)
      "<action-text-attachment#{attachment_attrs}>#{modified_content}</action-text-attachment>"
    end

    def attachment_filename(attachment_tag, attachable)
      filename_match = attachment_tag.match(/filename="([^"]+)"/)
      filename_match ? filename_match[1] : attachable.filename.to_s
    end

    def extract_attachable_from_attachment(attachment_tag)
      sgid = attachment_tag[/sgid="([^"]+)"/, 1]
      return if sgid.blank?

      ActionText::Attachable.from_attachable_sgid(sgid)
    rescue StandardError => e
      Rails.logger.debug "Error extracting attachable from sgid: #{e.message}"
      nil
    end

    def extract_blob_from_attachment(attachment_tag)
      attachable = extract_attachable_from_attachment(attachment_tag)
      attachable if attachable.is_a?(ActiveStorage::Blob)
    end

    def boolean_or_enum?(model, key, value)
      value.in?([true, false]) || model.class.defined_enums.key?(key)
    end

    def association_key?(model, key)
      return false unless key.end_with?('_id') || key == 'id'

      association_name = key.delete_suffix('_id').presence || key
      model.respond_to?(key) && model.respond_to?(association_name)
    end

    def format_association_label(model, key, value)
      return '-' if value.blank?

      association_name = key.delete_suffix('_id').presence || key

      association_reflection = model.class.reflect_on_association(association_name)
      return value.to_s if association_reflection.nil?

      association_class = association_reflection.class_name.safe_constantize
      return value.to_s if association_class.nil?

      historical_record = association_class.find_by(id: value)
      return value.to_s if historical_record.nil?

      find_display_label(historical_record) || fallback_label(historical_record)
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
