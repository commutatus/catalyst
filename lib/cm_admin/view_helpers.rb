module CmAdmin
  module ViewHelpers
    Dir["#{File.expand_path('view_helpers', __dir__)}/*.rb"].each { |f| require f }
    require_relative '../../app/helpers/environment_helper'
    require_relative '../../app/helpers/cm_admin/cm_email_log_helper'

    include ActionDropdownHelper
    include CmEmailLogHelper
    include FieldDisplayHelper
    include FilterHelper
    include FormHelper
    include IndexPreferencePopupHelper
    include NavigationHelper
    include PageInfoHelper
    include WidgetHelper
    include EnvironmentHelper
    include AuthorizationHelper
    include NestedFormHelper
    include SharedHelper

    # Included Rails view helper
    include ActionView::Helpers::AssetTagHelper
    include ActionView::Helpers::FormTagHelper
    include ActionView::Helpers::TagHelper
    include ActionView::Helpers::NumberHelper

    def export_modal(klass, action_name: :index, associated_klass: nil, required_filters: nil, columns: nil, modal_id: nil, table_source_method: nil)
      has_default_email = Rails.configuration.x.project_settings.default_from_email.present?
      tag.div class: 'modal fade form-modal', id: modal_id, role: 'dialog', data: { behaviour: 'export-modal' }, aria: { labelledby: modal_id } do
        tag.div class: 'modal-dialog modal-dialog-centered modal-dialog-scrollable', role: 'document' do
          tag.div class: (has_default_email ? 'export-modal-content' : 'modal-content').to_s, data: { behaviour: 'export-modal-content' } do
            if has_default_email
              modal_content(klass, action_name, associated_klass, required_filters, columns, modal_id, table_source_method)
            else
              modal_content_with_error(modal_id)
            end
          end
        end
      end
    end

    def modal_content(klass, action_name, associated_klass, _required_filters, columns = nil, modal_id = 'exportModalLabel',
                      table_source_method = nil)
      concat modal_header(modal_id)
      concat modal_body(klass, action_name, associated_klass, columns, table_source_method)
      concat modal_footer
    end

    def modal_header(modal_id = 'exportModalLabel')
      tag.div class: 'modal-header' do
        concat tag.h5 'Export Data', class: 'modal-title', id: modal_id, data: { behaviour: 'export-modal-title' }
        concat tag.button type: 'button', class: 'btn-close', data: { bs_dismiss: 'modal' }, aria: { label: 'Close' }
      end
    end

    def modal_body(klass, action_name, associated_klass, columns = nil, table_source_method = nil)
      form_id = "export-to-file-form-#{action_name.to_s.gsub(/[^a-zA-Z0-9]/, '')}"
      tag.div class: 'modal-body', data: { behaviour: 'export-modal-body-form' } do
        form_tag cm_admin.send('send_export_email_path'), id: form_id, style: 'width: 100%;', class: 'cm-admin-csv-export-form',
                                                          data: { turbo: false, behaviour: 'export-form-submit' } do
          concat export_scope_alert
          concat tag.p "You'll receive the exported file in your email soon.", class: 'hidden', data: { behaviour: 'export-processing' }
          concat(content_tag(:div, class: 'export-form-container', data: { behaviour: 'export-form-container' }) do
            concat tag.label 'Select columns to export', class: 'required-label mb-2'
            concat(content_tag(:div, class: 'column export-select-container') do
              concat check_box_tag('select_all', '1', false, class: 'form-check-input', data: { behaviour: 'export-select-all' })
              concat 'All'
            end)
            concat hidden_field_tag 'class_name', klass.name.to_s
            concat hidden_field_tag 'associated_class_name', associated_klass&.name.to_s.presence
            concat hidden_field_tag 'parent_id', params[:id]
            concat hidden_field_tag 'child_records', @current_action&.child_records
            concat hidden_field_tag 'action_name', @current_action&.name
            concat hidden_field_tag 'table_source_method', table_source_method if table_source_method.present?
            concat hidden_field_tag 'filters', '', data: { behaviour: 'export-filters-input' }
            concat hidden_field_tag 'url', '', data: { behaviour: 'export-url-input' }
            concat hidden_field_tag 'selected_ids', '', data: { behaviour: 'export-selected-ids-input' }

            concat checkbox_row(klass, action_name, columns)
          end)
        end
      end
    end

    def modal_footer
      tag.div class: 'modal-footer', data: { behaviour: 'export-modal-footer' } do
        concat tag.button 'Close', type: 'button', class: 'btn btn-secondary', data: { bs_dismiss: 'modal' }
        concat tag.button 'Export', type: 'submit', class: 'btn btn-primary', data: { behaviour: 'export-submit' }
      end
    end

    def modal_content_with_error(modal_id = 'exportModalLabel')
      concat(content_tag(:div, class: 'modal-header') do
        concat tag.h5 'Export Data', class: 'modal-title', id: modal_id, data: { behaviour: 'export-modal-title' }
        concat tag.button type: 'button', class: 'btn-close', data: { bs_dismiss: 'modal' }, aria: { label: 'Close' }
      end)
      concat(content_tag(:div, class: 'modal-body') do
        p "Your application does not have a default sender, so we can't send out any emails, please contact a developer."
      end)
    end

    def checkbox_row(klass, action_name, columns = nil)
      is_dashboard_export = @current_action&.action_type == :dashboard
      tag.div class: 'row' do
        concat create_custom_checkbox('_record_url', 'URL') unless is_dashboard_export
        if columns.present?
          concat id_export_checkboxes(columns) unless is_dashboard_export
          columns_to_render = columns
          columns_to_render.each do |column|
            field_name = column.is_a?(Hash) ? column[:field] : column.field_name
            label = column.is_a?(Hash) ? column[:label] : column.header
            next if column.is_a?(CmAdmin::Models::Column) && !column.exportable

            concat create_custom_checkbox(field_name, label)
          end
        else
          klass.available_fields[action_name]&.select(&:exportable)&.each do |column|
            next if %w[id formatted_id].include?(column.field_name.to_s)

            concat create_checkbox(column)
          end
        end
      end
    end

    def id_export_checkboxes(columns)
      has_formatted_id = columns.map(&:field_name)&.include?(:formatted_id)
      has_no_id = columns.map(&:field_name)&.exclude?(:id)

      return unless has_formatted_id || has_no_id

      safe_join([create_custom_checkbox('id', 'System ID')])
    end

    def create_checkbox(column)
      tag.div do
        concat check_box_tag('columns[]', column.field_name, false, id: column.field_name.to_s.gsub('/', '-'), class: 'form-check-input',
                                                                    data: { behaviour: 'export-checkbox' })
        concat " #{column.header.to_s.gsub('/', '_')}"
      end
    end

    def create_custom_checkbox(field_name, label)
      tag.div do
        concat check_box_tag('columns[]', field_name, false, id: field_name.to_s.gsub('/', '-'), class: 'form-check-input',
                                                             data: { behaviour: 'export-checkbox' })
        concat " #{label.to_s.gsub('/', '_')}"
      end
    end

    def humanized_ar_collection_count(count, model_name)
      table_name = count == 1 ? model_name.singularize : model_name.pluralize
      "#{number_with_delimiter(count.to_i)} #{table_name.humanize.downcase} found"
    end

    def toast_message(message, toast_type)
      toast_color = { 'success' => 'text-white bg-success', 'alert' => 'text-white bg-danger' }.fetch(toast_type, '')
      tag.div class: 'cm-toast-container' do
        tag.div class: "toast #{toast_color}", role: 'alert', 'aria-live': 'assertive', 'aria-atomic': 'true', data: { behaviour: 'toast' } do
          tag.div class: 'd-flex' do
            concat tag.div message.html_safe, class: 'toast-body'
            concat tag.button '', type: 'button', class: "btn-close me-2 m-auto #{'btn-close-white' if toast_type == 'alert'}",
                                  data: { 'bs-dismiss': 'toast' }, 'aria-label': 'Close'
          end
        end
      end
    end

    def project_name_with_env
      "#{env_prefix}#{CmAdmin.config.project_name}"
    end

    def title_name_with_env
      "#{env_prefix}#{Loofah.fragment(action_title.to_s).text(encode_special_chars: false).presence || CmAdmin.config.project_name}"
    end

    CM_AUTH_IDENTIFIER_OPTIONS = {
      phone: { label: 'Mobile Number', placeholder: 'Enter your mobile number', field_method: :text_field },
      email: { label: 'Email', placeholder: 'Enter your email', field_method: :email_field },
      phone_and_email: { label: 'Email or Mobile Number', placeholder: 'Enter your email or mobile number', field_method: :text_field }
    }.freeze

    def cm_auth_identifier_options
      CM_AUTH_IDENTIFIER_OPTIONS.fetch(CmAdmin.config.otp_delivery_channel, CM_AUTH_IDENTIFIER_OPTIONS[:phone_and_email])
    end

    def cm_auth_identifier_label
      cm_auth_identifier_options[:label]
    end

    def cm_auth_identifier_placeholder
      cm_auth_identifier_options[:placeholder]
    end

    def cm_auth_identifier_field_method
      cm_auth_identifier_options[:field_method]
    end

    def cm_auth_identifier_oninput
      sync = "document.getElementById('legacy-user-email-field').value = this.value;"
      return sync unless CmAdmin.config.otp_delivery_channel == :phone

      "this.value = this.value.replace(/[^0-9+\\-\\s]/g, ''); #{sync}"
    end

    def cm_auth_layout_class
      auth_layout = PLATFORM_SETTINGS['login-layout'] || 'background_image'
      login_image_url = if PLATFORM_SETTINGS['login-image'].respond_to?(:call)
                          PLATFORM_SETTINGS['login-image'].call
                        else
                          PLATFORM_SETTINGS['login-image']
                        end
      classes = auth_layout == 'split_screen' ? 'split-screen-layout' : 'background-image-layout'
      classes += ' no-image' if auth_layout == 'background_image' && login_image_url.blank?
      classes
    end

    def export_scope_alert
      body_content = <<~HTML
        <ul>
          <li><strong>Selected rows:</strong> Exports only the rows selected on the current page.</li>
          <li><strong>Filtered view (no rows selected):</strong> Exports only records matching the applied filters.</li>
          <li><strong>No selection or filters:</strong> Exports all records in this module.</li>
        </ul>
        <p><strong>Note:</strong> If both filters and record selections are used, only the selected records from the current page will be exported.</p>
      HTML
      alert = CmAdmin::Models::Alert.new(
        header: 'Export Scope',
        body: body_content,
        type: :info,
        html_attrs: { class: 'mb-3' }
      )
      icon_class = 'fa fa-circle-info'
      render partial: 'cm_admin/main/alert_banner', locals: { alert: alert, icon_class: icon_class }
    end

    def cm_auth_style_for(required_layout)
      auth_layout = PLATFORM_SETTINGS['login-layout'] || 'background_image'
      login_image_url = if PLATFORM_SETTINGS['login-image'].respond_to?(:call)
                          PLATFORM_SETTINGS['login-image'].call
                        else
                          PLATFORM_SETTINGS['login-image']
                        end

      return unless auth_layout == required_layout
      return unless login_image_url.present?

      "background-image: url(#{login_image_url});"
    end
  end
end
