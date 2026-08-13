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
        errors.each do |error|
          message = error[1].instance_of?(Array) ? error[1].join(', ') : error[1]
          concat content_tag(:div, error[0].titleize + ' - ' + message)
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

    def normalize_cm_bc(cm_bc_param)
      return [] if cm_bc_param.blank?

      if cm_bc_param.is_a?(Array)
        return cm_bc_param.map do |e|
          e.is_a?(ActionController::Parameters) ? e.to_unsafe_h : e
        end
      end

      hash = cm_bc_param.is_a?(ActionController::Parameters) ? cm_bc_param.to_unsafe_h : cm_bc_param
      return [] unless hash.is_a?(Hash)

      if hash.key?('model') || hash.key?(:model)
        [hash]
      else
        hash.sort_by { |k, _| k.to_i }.map(&:last).select do |v|
          v.is_a?(Hash) || v.is_a?(ActionController::Parameters)
        end.map { |v| v.is_a?(ActionController::Parameters) ? v.to_unsafe_h : v }
      end
    end

    def build_cm_bc_chain(new_entry, existing_cm_bc = nil)
      chain = normalize_cm_bc(existing_cm_bc)
      new_model = new_entry['model'] || new_entry[:model]
      new_id = new_entry['id'] || new_entry[:id]
      truncate_idx = chain.index do |entry|
        (entry['model'] || entry[:model]) == new_model && (entry['id'] || entry[:id]) == new_id
      end
      chain = chain[0...truncate_idx] if truncate_idx
      chain + [new_entry]
    end

    def cm_bc_query_string(chain)
      return '' if chain.blank?

      chain.each_with_index.map do |entry, idx|
        entry.to_query("cm_bc[#{idx}]")
      end.join('&')
    end

    def append_query_to_url(url, query_string)
      return url if query_string.blank?

      separator = url.include?('?') ? '&' : '?'
      "#{url}#{separator}#{query_string}"
    end

    def append_cm_bc_to_url(url, chain)
      return url if url.blank? || chain.blank?

      uri = URI.parse(url)
      query_params = Rack::Utils.parse_nested_query(uri.query)
      query_params['cm_bc'] = chain
      uri.query = query_params.to_query
      uri.to_s
    rescue URI::InvalidURIError
      url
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

        bc_chain = normalize_cm_bc(params[:cm_bc])

        if bc_chain.present?
          bc_chain.each_with_index do |entry, idx|
            bc_model    = entry['model'] || entry[:model]
            bc_id       = entry['id'] || entry[:id]
            bc_assoc    = entry['associated'] || entry[:associated]
            bc_parent   = CmAdmin::Model.find_by(name: bc_model.classify)
            bc_plural   = bc_parent&.model_name&.pluralize || bc_model.pluralize
            bc_show_key = bc_parent&.available_actions&.find { |a| a.name == "show" }&.page_title

            partial_chain = bc_chain[0...idx]

            prev_assoc = idx > 0 ? (bc_chain[idx - 1]['associated'] || bc_chain[idx - 1][:associated]) : nil
            skip_index = prev_assoc.present? && prev_assoc.pluralize == bc_model.pluralize

            unless skip_index
              links << { text: "#{bc_plural} /", path: cm_admin.send("cm_index_#{bc_model}_path", view_type: params[:view_type]) }
            end

            bc_title = bc_id.to_s.titleize
            if bc_show_key.is_a?(Symbol)
              bc_obj = fetch_model_record(bc_model.classify.safe_constantize, bc_id)
              bc_title = begin
                bc_obj.send(bc_show_key)
              rescue StandardError
                bc_id.to_s
              end
            end
            bc_show_path = cm_admin.send("cm_show_#{bc_model}_path", bc_id, view_type: params[:view_type])
            bc_show_path = append_cm_bc_to_url(bc_show_path, partial_chain) if partial_chain.present?
            links << { text: "#{bc_title} /", path: bc_show_path }

            if bc_assoc.present?
              association_name = if cm_admin.respond_to?("cm_#{bc_assoc.pluralize}_#{bc_model}_path")
                                   bc_assoc.pluralize
                                 else
                                   bc_assoc
                                 end
              path = cm_admin.send("cm_#{association_name}_#{bc_model}_path", bc_id, view_type: params[:view_type])
              path = append_cm_bc_to_url(path, partial_chain) if partial_chain.present?
              links << { text: "#{bc_assoc.titleize} /", path: path }
            end
          end

          show_path = cm_admin.send("cm_show_#{model_name}_path", params[:id], cm_bc: bc_chain)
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
      html = html.gsub(/<img\b(?=[^>]*\bstyle=)/i) { |m| m.sub(/\bstyle="/, 'style="max-width:100%;height:auto;display:block;') }
      html = html.gsub(/<img\b(?![^>]*\bstyle=)/i, '<img style="max-width:100%;height:auto;display:block;"')

      # Process action-text-attachment elements for email
      # Original URLs lack 'filename' param, causing PDFs to download as PNG.
      # We regenerate URLs with 'filename' to ensure correct Content-Disposition header.
      html = html.gsub(/<action-text-attachment[^>]*>.*?<\/action-text-attachment>/m) do |attachment_tag|
        # Extract sgid to identify the blob
        sgid_match = attachment_tag.match(/sgid="([^"]+)"/)
        next attachment_tag unless sgid_match

        blob = extract_blob_from_sgid(sgid_match[1])
        next attachment_tag unless blob

        # Get original filename from tag or blob metadata
        filename_match = attachment_tag.match(/filename="([^"]+)"/)
        filename = filename_match ? filename_match[1] : blob.filename.to_s
        escaped_filename = ERB::Util.html_escape(filename)

        # Generate absolute URL forcing download. rails_blob_url already appends
        # blob.filename, so we only pass disposition: 'attachment' here.
        download_url = Rails.application.routes.url_helpers.rails_blob_url(blob, disposition: 'attachment')

        # Return clean email-friendly HTML (no preview images, simple download link)
        "<figure class=\"attachment attachment--file attachment--#{blob.filename.extension}\">" \
          "<figcaption class=\"attachment__caption\">" \
            "<a href=\"#{download_url}\" class=\"attachment__name\" title=\"Download #{escaped_filename}\">#{escaped_filename}</a>" \
            " <span class=\"attachment__size\">#{number_to_human_size(blob.byte_size)}</span>" \
          "</figcaption>" \
        "</figure>"
      end

      html.html_safe
    end

    def comment_content_with_downloads(content)
      return content if content.blank?

      html = content.to_s
      
      # Process action-text-attachment elements
      html = html.gsub(/<action-text-attachment([^>]*)>(.*?)<\/action-text-attachment>/m) do |attachment_tag|
        attachment_attrs = $1
        attachment_content = $2
        
        # Extract sgid from the attachment
        sgid_match = attachment_tag.match(/sgid="([^"]+)"/)
        if sgid_match
          sgid = sgid_match[1]
          # Extract blob from sgid
          blob = extract_blob_from_sgid(sgid)
          
          if blob
            # Extract filename and filesize from the attachment
            filename_match = attachment_tag.match(/filename="([^"]+)"/)
            filesize_match = attachment_tag.match(/filesize="(\d+)"/)
            
            filename = filename_match ? filename_match[1] : blob.filename
            filesize = filesize_match ? filesize_match[1].to_i : blob.byte_size
            
            # Use Rails blob URL with disposition=attachment to force download
            download_url = Rails.application.routes.url_helpers.rails_blob_path(blob, disposition: "attachment")
            
            # Replace only the figcaption content in the existing figure
            modified_content = attachment_content.gsub(/<figcaption[^>]*>.*?<\/figcaption>/m) do |figcaption_tag|
              new_caption = content_tag(:figcaption, class: 'attachment__caption') do
                content_tag(:div, class: 'attachment__info') do
                  concat(
                    link_to(download_url, 
                      class: 'attachment__name', 
                      title: "Download #{filename}"
                    ) { filename }
                  )
                  concat(
                    link_to(download_url, 
                      class: 'attachment__download', 
                      title: "Download #{filename}"
                    ) { content_tag(:i, '', class: 'fa-solid fa-download') }
                  )
                  concat(content_tag(:span, number_to_human_size(filesize), class: 'attachment__size'))
                end
              end
              new_caption
            end
            
            # Return the complete action-text-attachment with modified figure
            "<action-text-attachment#{attachment_attrs}>#{modified_content}</action-text-attachment>"
          else
            attachment_tag
          end
        else
          attachment_tag
        end
      end
      
      html.html_safe
    end

    private

    def action_text_source_html(content)
      return content.to_s if content.blank?

      body = content.try(:body)
      body.respond_to?(:to_html) ? body.to_html : content.to_s
    end

    def extract_blob_from_sgid(sgid)
      begin
        # Use ActionText's Attachable.from_attachable_sgid to extract the blob
        attachable = ActionText::Attachable.from_attachable_sgid(sgid)
        # If it's a blob, return it
        attachable if attachable.is_a?(ActiveStorage::Blob)
      rescue => e
        Rails.logger.debug "Error extracting blob from sgid: #{e.message}"
        nil
      end
    end

    def create_enhanced_figure(blob, url, filename, filesize)
      content_tag(:figure, class: "attachment attachment--#{blob.representable? ? 'preview' : 'file'} attachment--#{blob.filename.extension}") do
        if blob.representable?
          concat(image_tag(blob.representation(resize_to_limit: [1024, 768])))
        end
        
        concat(
          content_tag(:figcaption, class: 'attachment__caption') do
            content_tag(:div, class: 'attachment__info') do
              concat(
                link_to(url, 
                  class: 'attachment__name', 
                  title: "Download #{filename}"
                ) { filename }
              )
              concat(
                link_to(url, 
                  class: 'attachment__download', 
                  title: "Download #{filename}"
                ) { content_tag(:i, '', class: 'fa-solid fa-download') }
              )
              concat(content_tag(:span, number_to_human_size(filesize), class: 'attachment__size'))
            end
          end
        )
      end.html_safe
    end

    def create_enhanced_attachment(blob, url, filename, filesize)
      content_tag(:div, class: 'lexxy-attachment') do
        concat(create_enhanced_figure(blob, url, filename, filesize))
      end.html_safe
    end

    def create_attachment_with_download(original_figure, blob)
      # Extract the original figure content
      doc = Nokogiri::HTML::DocumentFragment.parse(original_figure)
      figure = doc.at_css('figure')
      
      # Find or create the caption
      caption = figure.at_css('figcaption') || figure.add_child('<figcaption></figcaption>').first
      
      # Clear existing caption content
      caption.inner_html = ''
      
      # Create new attachment info with download functionality
      download_url = Rails.application.routes.url_helpers.rails_blob_path(blob, disposition: "attachment")
      attachment_info = content_tag(:div, class: 'attachment__info') do
        concat(
          link_to(download_url, 
            class: 'attachment__name', 
            title: "Download #{blob.filename}"
          ) { blob.filename }
        )
        concat(
          link_to(download_url, 
            class: 'attachment__download', 
            title: "Download #{blob.filename}"
          ) { content_tag(:i, '', class: 'fa-solid fa-download') }
        )
        concat(content_tag(:span, number_to_human_size(blob.byte_size), class: 'attachment__size'))
      end
      
      caption.inner_html = attachment_info
      
      # Add CSS classes for styling
      figure['class'] = figure['class'] + ' lexxy-attachment'
      
      doc.to_html.html_safe
    end

    private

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
