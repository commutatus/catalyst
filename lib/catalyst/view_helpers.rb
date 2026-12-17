module Catalyst
  module ViewHelpers
    Dir["#{File.expand_path("view_helpers", __dir__)}/*.rb"].each { |f| require f }
    require_relative "../../app/helpers/environment_helper"
    require_relative "../../app/helpers/catalyst/ct_email_log_helper"
    require_relative "../../app/helpers/catalyst/ct_webhook_event_helper"
    require_relative "../../app/helpers/catalyst/user_group_helper"
    require_relative "../../app/helpers/catalyst/filter_options_helper"

    include Catalyst::RouteHelper
    include ActionDropdownHelper
    include AdvancedFilterHelper
    include CalendarHelper
    include CtEmailLogHelper
    include CtWebhookEventHelper
    include FieldDisplayHelper
    include FilterHelper
    include FilterOptionsHelper
    include FormHelper
    include IndexToolbarHelper
    include NavigationHelper
    include PageInfoHelper
    include WidgetHelper
    include EnvironmentHelper
    include UserGroupHelper
    include NestedFormHelper
    include SharedHelper
    include SortHelper
    include TranslationHelper

    # Included Rails view helper
    include ActionView::Helpers::AssetTagHelper
    include ActionView::Helpers::FormTagHelper
    include ActionView::Helpers::TagHelper
    include ActionView::Helpers::NumberHelper

    def export_modal(klass, action_name: :index, associated_klass: nil, required_filters: nil, columns: nil, modal_id: nil, table_source_method: nil)
      has_default_email = Rails.configuration.x.project_settings.default_from_email.present?
      tag.dialog class: "dialog dialog-scrollable form-modal", id: modal_id, data: {behaviour: "export-modal"}, aria: {labelledby: modal_id} do
        tag.div class: (has_default_email ? "export-modal-content" : "ct-dialog-content").to_s, data: {behaviour: "export-modal-content"} do
          if has_default_email
            modal_content(klass, action_name, associated_klass, required_filters, columns, modal_id, table_source_method)
          else
            modal_content_with_error(modal_id)
          end
        end
      end
    end

    def modal_content(klass, action_name, associated_klass, _required_filters, columns = nil, modal_id = "exportModalLabel",
      table_source_method = nil)
      concat modal_header(modal_id)
      concat modal_body(klass, action_name, associated_klass, columns, table_source_method)
      concat modal_footer
    end

    def modal_header(modal_id = "exportModalLabel")
      tag.div class: "dialog-header" do
        concat tag.h5 "Export Data", class: "dialog-title", id: modal_id, data: {behaviour: "export-modal-title"}
        concat tag.button type: "button", class: "btn-close", data: {bs_dismiss: "dialog"}, aria: {label: "Close"}
      end
    end

    def modal_body(klass, action_name, associated_klass, columns = nil, table_source_method = nil)
      form_id = "export-to-file-form-#{action_name.to_s.gsub(/[^a-zA-Z0-9]/, "")}"
      tag.div class: "dialog-body", data: {behaviour: "export-modal-body-form"} do
        form_tag catalyst.send_export_email_path, id: form_id, style: "width: 100%;", class: "catalyst-csv-export-form",
          data: {turbo: false, behaviour: "export-form-submit"} do
          concat export_scope_alert
          concat tag.p "You'll receive the exported file in your email soon.", class: "hidden", data: {behaviour: "export-processing"}
          concat(content_tag(:div, class: "export-form-container", data: {behaviour: "export-form-container"}) do
            concat tag.label "Select columns to export", class: "required-label mb-3"
            concat(content_tag(:div, class: "column export-select-container") do
              concat check_box_tag("select_all", "1", false, class: "check check-sm", data: {behaviour: "export-select-all"})
              concat "All"
            end)
            concat hidden_field_tag "class_name", klass.name.to_s
            concat hidden_field_tag "associated_class_name", associated_klass&.name.to_s.presence
            concat hidden_field_tag "parent_id", params[:id]
            concat hidden_field_tag "child_records", @current_action&.child_records
            concat hidden_field_tag "action_name", @current_action&.name
            concat hidden_field_tag "table_source_method", table_source_method if table_source_method.present?
            concat hidden_field_tag "filters", "", data: {behaviour: "export-filters-input"}
            concat hidden_field_tag "url", "", data: {behaviour: "export-url-input"}
            concat hidden_field_tag "selected_ids", "", data: {behaviour: "export-selected-ids-input"}
            concat hidden_field_tag "calendar_day", "", data: {behaviour: "export-calendar-day-input"}

            concat checkbox_row(klass, action_name, columns)
          end)
        end
      end
    end

    def modal_footer
      tag.div class: "dialog-footer", data: {behaviour: "export-modal-footer"} do
        concat tag.button "Close", type: "button", class: "btn-secondary", data: {bs_dismiss: "dialog"}
        concat tag.button "Export", type: "submit", class: "btn btn-primary", data: {behaviour: "export-submit"}
      end
    end

    def modal_content_with_error(modal_id = "exportModalLabel")
      concat(content_tag(:div, class: "dialog-header") do
        concat tag.h5 "Export Data", class: "dialog-title", id: modal_id, data: {behaviour: "export-modal-title"}
        concat tag.button type: "button", class: "btn-close", data: {bs_dismiss: "dialog"}, aria: {label: "Close"}
      end)
      concat(content_tag(:div, class: "dialog-body") do
        p "Your application does not have a default sender, so we can't send out any emails, please contact a developer."
      end)
    end

    def checkbox_row(klass, action_name, columns = nil)
      is_dashboard_export = @current_action&.action_type == :dashboard
      tag.div class: "row" do
        concat create_custom_checkbox("_record_url", "URL") unless is_dashboard_export
        if columns.present?
          concat id_export_checkboxes(columns) unless is_dashboard_export
          columns_to_render = columns
          columns_to_render.each do |column|
            field_name = column.is_a?(Hash) ? column[:field] : column.field_name
            label = column.is_a?(Hash) ? column[:label] : column.header
            next if column.is_a?(Catalyst::Models::Column) && !column.exportable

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

      safe_join([create_custom_checkbox("id", "System ID")])
    end

    def create_checkbox(column)
      tag.div do
        concat check_box_tag("columns[]", column.field_name, false, id: column.field_name.to_s.tr("/", "-"), class: "check check-sm",
          data: {behaviour: "export-checkbox"})
        concat " #{column.header.to_s.tr("/", "_")}"
      end
    end

    def create_custom_checkbox(field_name, label)
      tag.div do
        concat check_box_tag("columns[]", field_name, false, id: field_name.to_s.tr("/", "-"), class: "check check-sm",
          data: {behaviour: "export-checkbox"})
        concat " #{label.to_s.tr("/", "_")}"
      end
    end

    def humanized_ar_collection_count(count, model_name, estimated: false)
      table_name = (count == 1) ? model_name.singularize : model_name.pluralize
      "#{number_with_delimiter(count.to_i)}#{"+" if estimated} #{table_name.humanize.downcase} found"
    end

    FLASH_TAGS = %w[a b br code div em i li ol p small span strong u ul].freeze
    FLASH_ATTRIBUTES = %w[aria-hidden class href rel target].freeze

    # Flashes lose their html_safe status in the session, so record and error text is escaped where a message
    # is built. This only lets basic markup through, for flashes set without escaping.
    def flash_html(message)
      sanitize(message.to_s, tags: FLASH_TAGS, attributes: FLASH_ATTRIBUTES)
    end

    def toast_message(message, toast_type)
      toast_color = {"success" => "toast-success", "alert" => "toast-danger"}.fetch(toast_type, "")
      tag.div class: "ct-toast-container" do
        tag.div class: "toast #{toast_color}", role: "alert", "aria-live": "assertive", "aria-atomic": "true", data: {behaviour: "toast", controller: "toast"} do
          tag.div class: "d-flex" do
            concat tag.div flash_html(message), class: "toast-body"
            concat tag.button "", type: "button", class: "btn-close me-3 m-auto",
              data: {"bs-dismiss": "toast"}, "aria-label": "Close"
          end
        end
      end
    end

    def project_name_with_env
      "#{env_prefix}#{Catalyst.config.project_name}"
    end

    def title_name_with_env
      "#{env_prefix}#{Loofah.fragment((@model ? action_title : @page_title).to_s).text(encode_special_chars: false).presence || Catalyst.config.project_name}"
    end

    CT_AUTH_IDENTIFIER_OPTIONS = {
      phone: {label: "Mobile Number", placeholder: "Enter your mobile number", field_method: :telephone_field},
      email: {label: "Email", placeholder: "Enter your email", field_method: :email_field}
    }.freeze

    def ct_auth_layout_class
      auth_layout = Catalyst::PlatformSettings.fetch("login-layout", "background_image")
      login_image_url = Catalyst::PlatformSettings.fetch("login-image", nil)
      classes = (auth_layout == "split_screen") ? "split-screen-layout" : "background-image-layout"
      classes += " no-image" if auth_layout == "background_image" && login_image_url.blank?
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
      render Catalyst::UI::Alert::Component.new(header: "Export Scope", body: body_content, type: :info, class: "mb-5")
    end

    def ct_auth_style_for(required_layout)
      auth_layout = Catalyst::PlatformSettings.fetch("login-layout", "background_image")
      login_image_url = Catalyst::PlatformSettings.fetch("login-image", nil)

      return unless auth_layout == required_layout
      return unless login_image_url.present?

      "background-image: url(#{login_image_url});"
    end
  end
end
