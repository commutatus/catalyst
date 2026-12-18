module Catalyst
  module ViewHelpers
    module FieldDisplayHelper
      include Catalyst::Models::Utils::CopyableHelper

      SAFE_LINK_SCHEMES = %w[http https mailto tel].freeze

      def display_copy_button?(field, ar_object)
        return false unless copyable_enabled?(field, ar_object)

        field_value = get_field_value(ar_object, field)
        content_to_copy?(field_value)
      end

      def copy_to_clipboard_button
        content_tag(:button, class: "cell-copy-btn", type: "button",
          data: {controller: "copy", action: "click->copy#copy", bs_toggle: "tooltip",
                 bs_placement: "top", bs_title: "Copy text"},
          "aria-label": "Copy text") do
          content_tag(:i, "", class: "fa-regular fa-copy")
        end
      end

      def ct_field_attributes(field, type: field.field_type)
        {"data-ct-field-name" => field.field_name.to_s, "data-ct-field-type" => (type || :string).to_s}
      end

      def show_field_value(ar_object, field, for_export: false, for_card_index: false, for_show_page: false)
        field_type = field.field_type || :string
        case field_type
        when :boolean
          format_boolean_value(ar_object.send(field.field_name))
        when :integer
          ar_object.send(field.field_name).to_s
        when :decimal
          ar_object.send(field.field_name).to_f.round(field.precision).to_s if ar_object.send(field.field_name)
        when :string, :text
          value = ar_object.send(field.field_name).presence
          safe_i18n_key?(value) ? I18n.t(value, default: value) : value
        when :datetime
          field_value = ar_object.send(field.field_name)
          return unless field_value.present?

          field_value = DateTime.parse(field_value.to_s)
          return field_value.strftime("%Y-%m-%d %H:%M:%S %Z") if for_export

          format_datetime_display(ar_object, field, field_value)
        when :date
          return unless ar_object.send(field.field_name).present?

          field_value = Date.parse(ar_object.send(field.field_name).to_s)
          field_value.strftime(field.format || "%b %-d, %Y").to_s
        when :rich_text
          rich_text = ar_object.send(field.field_name)
          rich_text = sanitized_rich_text(rich_text)
          rich_text = rich_text_content_with_video_player(rich_text) if for_show_page
          content_tag(:div, rich_text, class: "lexxy-content")
        when :money
          humanized_money(ar_object.send(field.field_name))
        when :money_with_symbol
          humanized_money_with_symbol(ar_object.send(field.field_name))
        when :custom
          send(field.helper_method, ar_object, field.field_name)
        when :link
          link = ar_object.send(field.field_name)
          return unless link.present?

          link_text = field.link_text.is_a?(Symbol) ? send(field.link_text, ar_object, field.field_name) : field.link_text
          safe_link(link_text, link)
        when :link_to_phone
          phone_number = ar_object.send(field.field_name).to_s
          content_tag(:a, href: "tel:#{phone_number}", class: "phone-link") do
            phone_number
          end
        when :link_to_email
          email = ar_object.send(field.field_name).to_s
          content_tag(:a, href: "mailto:#{email}", class: "email-link") do
            email
          end
        when :enum
          ar_object.send(field.field_name).to_s.titleize
        when :badge
          field_badge(field, ar_object.send(field.field_name.to_s))
        when :color_picker
          color = ar_object.send(field.field_name)
          return unless color.present?

          content_tag :div, class: "d-flex flex-wrap gap-3 align-items-center" do
            concat content_tag(:div, "", class: "color-shade-box", style: "background-color: #{color}")
            concat content_tag(:span, " #{color}")
          end
        when :attachment
          show_attachment_value(ar_object, field)
        when :drawer
          content_tag :div, class: "d-flex" do
            concat content_tag(:div, ar_object.send(field.field_name).to_s, class: "text-ellipsis")
            concat content_tag(:div, "View", class: "drawer-btn")
          end
        when :image
          attachment = ar_object.send(field.field_name)
          content_tag(:div, class: "d-flex") do
            if attachment.attached?
              if has_one_image_attached?(ar_object, field)
                attachment_with_preview(attachment, field, for_card_index:)
              elsif has_many_image_attached?(ar_object, field)
                attachment.map do |asset|
                  attachment_with_preview(asset, field, "mr-1", for_card_index:)
                end.join("\n").html_safe
              end
            else
              image_tag(Catalyst::FILE_NOT_AVAILABLE_IMAGE_PATH, height: field.height,
                width: field.width, class: "ct-file-placeholder")
            end
          end
        when :association
          associated_record = ar_object.send(field.association_name)
          return unless associated_record.present?

          association_name = Catalyst::Model.singular_route_key_for(associated_record.class.name)

          field_name = if field.association_type.to_s == "polymorphic"
            find_field_name(field, association_name)
          else
            field.field_name
          end
          return unless field_name

          display_text = associated_record.send(field_name)
          ct_model = Catalyst::Model.find_by(name: associated_record.class.name)
          return display_text unless is_show_action_available(ct_model, associated_record)

          link_to(display_text,
            ct_path(:show, association_name, associated_record),
            target: "_blank", data: {turbo_frame: "_top"})
        end
      rescue => e
        capture_field_error(e, ar_object, field.field_name)
      end

      # Plain text instead of a link when the URL could run a script, such as `javascript:`.
      def safe_link(text, url)
        text = text.presence&.to_s || url.to_s
        return text unless safe_link_url?(url)

        content_tag(:a, text, href: url, target: "_blank", data: {turbo_frame: "_top"})
      end

      def safe_first_column_field_text(ar_object, column)
        if column.field_name.is_a?(Array)
          record = ar_object.send(column.association_name)
          return if record.blank?

          method_name = find_field_name(column, Catalyst::Model.singular_route_key_for(record.class.name))
          record.send(method_name).presence if method_name
        else
          ar_object.send(column.field_name).presence
        end
      rescue => e
        capture_field_error(e, ar_object, column.field_name)
      end

      # Renders the field value wrapped in an inline-edit component when the
      # column/field opted in via `inline_edit:` and the current user may update
      # the record. Falls back to the plain display value otherwise.
      def inline_editable_field(ar_object, field, for_show_page: false)
        return show_field_value(ar_object, field, for_show_page:) unless inline_edit_enabled?(ar_object, field)

        config = field.inline_edit
        content_tag(:span, class: "inline-edit inline-edit--#{config[:type]}",
          data: inline_edit_data_attributes(ar_object, field, config)) do
          concat(inline_edit_trigger(ar_object, field, config, for_show_page:))
          concat(inline_edit_editor(ar_object, field, config))
          concat(inline_edit_error_line)
        end
      rescue => e
        capture_field_error(e, ar_object, field.field_name)
      end

      def inline_edit_value(ar_object, field, for_show_page: false)
        value = ERB::Util.html_escape(show_field_value(ar_object, field, for_show_page:))
        value.presence || inline_edit_placeholder(field)
      end

      def field_badge(field, value)
        status_value = value.to_s.to_sym
        render Catalyst::UI::Badge::Component.new(label: status_value.to_s.titleize.upcase,
          badge_class: field.badge_class[status_value].to_s, helper_text: field.badge_helper_texts[status_value].to_s)
      end

      def inline_edit_show_link(path)
        link_to(path, class: "inline-edit__show-link", title: "Open", aria: {label: "Open record"}, data: {turbo_frame: "_top"}) do
          tag.i(class: "fa-solid fa-arrow-up-right-from-square", aria: {hidden: "true"})
        end
      end

      def inline_edit_placeholder(field)
        tag.span(class: "inline-edit__placeholder") do
          concat(tag.span("—", class: "inline-edit__empty"))
          concat(tag.span("+ Add #{inline_edit_label(field).downcase}", class: "inline-edit__add"))
        end
      end

      private

      # Browsers ignore whitespace and control characters in a scheme, so they are removed before checking it.
      def safe_link_url?(url)
        scheme = url.to_s.gsub(/[\u0000-\u0020]/, "")[/\A([^\/?#:]*):/, 1]
        scheme.nil? || SAFE_LINK_SCHEMES.include?(scheme.downcase)
      end

      # Action Text sanitizes its own content; a plain text column holds whatever was saved.
      def sanitized_rich_text(value)
        html = value.to_s
        return html if html.html_safe?

        # Loading this class is what sets allowed_tags and allowed_attributes.
        ActionText::Content.name
        ActionText::ContentHelper.sanitizer.sanitize(html,
          tags: ActionText::ContentHelper.allowed_tags + %w[thead tfoot caption colgroup col],
          attributes: ActionText::ContentHelper.allowed_attributes).to_s.html_safe
      end

      def inline_edit_enabled?(ar_object, field)
        return false if field.inline_edit.blank?

        @_inline_edit_enabled ||= {}
        key = [field.object_id, ar_object.class.name, ar_object.id]
        return @_inline_edit_enabled[key] if @_inline_edit_enabled.key?(key)

        @_inline_edit_enabled[key] = inline_edit_allowed?(ar_object, field)
      end

      def inline_edit_allowed?(ar_object, field)
        return false unless ar_object.respond_to?(:"#{field.field_name}=")

        # The column/field may be declared on a parent model's tab action while
        # the row renders an associated record — resolve the declaring model
        # for the `inline_edit` flag, and the record's own model for the
        # edit-form and permission checks.
        declaring_model, record_model = inline_edit_models(ar_object)
        return false if declaring_model.blank? || record_model.blank?
        return false if declaring_model.inline_edit_action_for(field).blank?
        return false unless record_model.edit_form_field?(field.field_name, ar_object)
        return false if record_model.find_action("update").blank?
        return false if field.inline_edit[:type] == :dropdown && inline_edit_collection(ar_object, field, field.inline_edit).blank?

        inline_edit_permitted?(record_model, record_model.find_action("edit"), ar_object)
      rescue => e
        Catalyst.report_error(e, model: ar_object.class.name, field: field.field_name, record_id: ar_object.try(:id))
        false
      end

      # The permission-scope query runs once per record per request — without
      # this, every editable cell in a row would repeat it.
      def inline_edit_permitted?(record_model, edit_action, ar_object)
        @_inline_edit_permitted ||= {}
        cache_key = [record_model.name, edit_action.object_id, ar_object.id]
        return @_inline_edit_permitted[cache_key] if @_inline_edit_permitted.key?(cache_key)

        @_inline_edit_permitted[cache_key] = Catalyst::Authorization.display_action?(record_model.name, edit_action, ar_object)
      end

      def inline_edit_models(ar_object)
        @_inline_edit_models ||= {}
        @_inline_edit_models[ar_object.class.name] ||= begin
          record_model = Catalyst::Model.find_by(name: ar_object.class.name)
          [@model || record_model, record_model]
        end
      end

      def inline_edit_data_attributes(ar_object, field, config)
        declaring_model, record_model = inline_edit_models(ar_object)
        {
          controller: "inline-edit",
          inline_edit_url_value: ct_path(:update, ar_object, ar_object.id),
          inline_edit_field_value: field.field_name,
          inline_edit_model_value: declaring_model.name,
          inline_edit_action_value: declaring_model.inline_edit_action_for(field),
          inline_edit_param_value: record_model.name.underscore,
          inline_edit_type_value: config[:type],
          inline_edit_label_value: inline_edit_label(field)
        }
      end

      def inline_edit_label(field)
        field.try(:label).presence || field.try(:header).presence || field.field_name.to_s.titleize
      end

      def inline_edit_trigger(ar_object, field, config, for_show_page:)
        menu = config[:type] != :input
        data = {inline_edit_target: "trigger"}
        data.merge!(menu ? {bs_toggle: "menu", bs_strategy: "fixed", bs_placement: "bottom-start"} : {action: "inline-edit#open"})
        data[:bs_auto_close] = "outside" if config[:type] == :toggle
        aria = {label: "Edit #{inline_edit_label(field).downcase}"}
        aria = aria.merge(haspopup: "menu", expanded: "false") if menu
        content_tag(:button, type: "button", class: "inline-edit__trigger", data:, aria:) do
          concat(tag.span(inline_edit_value(ar_object, field, for_show_page:), class: "inline-edit__value",
            data: {inline_edit_target: "value"}))
          concat(tag.span(class: "inline-edit__status", data: {inline_edit_target: "status"}) do
            tag.i(class: "#{menu ? "fa-solid fa-chevron-down" : "fa-regular fa-pen"} inline-edit__icon", aria: {hidden: "true"})
          end)
        end
      end

      def inline_edit_editor(ar_object, field, config)
        case config[:type]
        when :toggle then inline_edit_toggle_menu(ar_object, field)
        when :dropdown then inline_edit_dropdown_menu(ar_object, field, config)
        else inline_edit_input(ar_object, field)
        end
      end

      def inline_edit_input(ar_object, field)
        content_tag(:span, class: "inline-edit__editor", hidden: true,
          data: {inline_edit_target: "editor", action: "keydown->inline-edit#keydown focusout->inline-edit#focusout"}) do
          concat(tag.input(type: "text", value: ar_object.send(field.field_name).to_s, class: "form-control",
            autocomplete: "off", aria: {label: inline_edit_label(field)}, data: {inline_edit_target: "input"}))
          concat(inline_edit_icon_button("fa-solid fa-check", "Save", "btn-solid theme-primary", "inline-edit#save"))
          concat(inline_edit_icon_button("fa-solid fa-xmark", "Cancel", "btn-outline theme-secondary", "inline-edit#cancel"))
          concat(tag.span(class: "inline-edit__hint", data: {inline_edit_target: "hint"}) do
            concat(tag.span { safe_join([tag.kbd("Enter"), " save"]) })
            concat(tag.span { safe_join([tag.kbd("Esc"), " cancel"]) })
          end)
          concat(tag.span(class: "inline-edit__hint inline-edit__hint--error", role: "alert", hidden: true,
            data: {inline_edit_target: "invalid"}))
        end
      end

      def inline_edit_icon_button(icon, label, variant, action)
        content_tag(:button, type: "button", class: "btn btn-icon #{variant}", aria: {label:},
          data: {action: "mousedown->inline-edit#keepFocus click->#{action}"}) do
          tag.i(class: icon, aria: {hidden: "true"})
        end
      end

      def inline_edit_dropdown_menu(ar_object, field, config)
        current = ar_object.send(field.field_name).to_s
        content_tag(:div, class: "menu inline-edit__menu", role: "listbox", aria: {label: inline_edit_label(field)}) do
          safe_join(inline_edit_collection(ar_object, field, config).map do |label, value|
            value = value.to_s
            content_tag(:button, type: "button", role: "option", class: ["menu-item", ("selected" if value == current)],
              aria: {selected: value == current}, data: {action: "inline-edit#pick", value:}) do
              concat(tag.span(inline_edit_option_display(field, label, value), class: "menu-item-content"))
              concat(tag.i(class: "fa-solid fa-check menu-item-check", aria: {hidden: "true"}))
            end
          end)
        end
      end

      def inline_edit_option_display(field, label, value)
        (field.field_type.to_s == "badge") ? field_badge(field, value) : label
      end

      def inline_edit_toggle_menu(ar_object, field)
        checked = ar_object.send(field.field_name).present?
        content_tag(:div, class: "menu inline-edit__menu") do
          content_tag(:label, class: "menu-item inline-edit__switch-item") do
            concat(tag.span(inline_edit_label(field), class: "menu-item-content"))
            concat(tag.span(format_boolean_value(checked), class: "inline-edit__switch-state", data: {inline_edit_target: "switchState"}))
            concat(content_tag(:span, class: "switch") do
              tag.input(type: "checkbox", role: "switch", switch: true, checked:,
                data: {inline_edit_target: "switch", action: "change->inline-edit#toggle"})
            end)
          end
        end
      end

      def inline_edit_error_line
        content_tag(:span, class: "inline-edit__error", role: "alert", hidden: true, data: {inline_edit_target: "error"}) do
          concat(tag.span(data: {inline_edit_target: "errorMessage"}))
          concat(content_tag(:button, "Retry", type: "button", class: "btn btn-link inline-edit__retry",
            data: {inline_edit_target: "retry", action: "inline-edit#retry"}))
        end
      end

      def inline_edit_collection(ar_object, field, config)
        if config[:collection].present?
          config[:collection]
        elsif config[:helper_method].present?
          send(config[:helper_method], ar_object, field.field_name)
        elsif ar_object.class.defined_enums.key?(field.field_name.to_s)
          ar_object.class.defined_enums[field.field_name.to_s].keys.map { |key| [key.titleize, key] }
        else
          []
        end
      end

      def format_datetime_display(ar_object, field, field_value)
        timezone = resolve_field_attribute(ar_object, field, :timezone)
        format = field.format || "%b %-d, %Y, %-l:%M %p"

        if timezone.present?
          field_value.in_time_zone(timezone).strftime(format)
        elsif field.display_as_local_time
          local_time(field_value, format)
        else
          field_value.strftime(format)
        end
      end

      def ct_info_tooltip(helper_text)
        return unless helper_text.present?

        render Catalyst::UI::InfoTooltip::Component.new(text: helper_text)
      end

      def capture_field_error(err, ar_object, field_name)
        Catalyst.report_error(err, model: ar_object.class.name, field: field_name, record_id: ar_object.try(:id))

        content_tag(:span, "ERR: Contact Support", class: "fg-danger", title: err.message)
      end

      def copyable_enabled?(field, ar_object)
        return false if field.copyable == false
        return true if field.copyable == true
        return field.copyable.call(ar_object) if field.copyable.respond_to?(:call)

        false
      end

      def get_field_value(ar_object, field)
        case field.field_type
        when :association
          ar_object.send(field.association_name)
        else
          ar_object.send(field.field_name)
        end
      rescue
        nil
      end

      # Sections are shared DSL config, so dynamic fields go on a per-request copy; memoized so the page and
      # dashboard_widgets see the same widget objects.
      def evaluate_dynamic_fields(section, ar_object)
        return section unless section.dynamic_fields.present?

        @evaluated_dynamic_sections ||= {}.compare_by_identity
        evaluated = (@evaluated_dynamic_sections[section] ||= {}.compare_by_identity)
        evaluated[ar_object] ||= build_dynamic_section(section, ar_object)
      end

      def build_dynamic_section(section, ar_object)
        section.dup.tap do |copy|
          copy.section_fields = []
          copy.widgets = []
          copy.rows = section.rows.dup
          copy.nested_table_fields = section.nested_table_fields.dup
          copy.nested_sections = section.nested_sections.dup
          copy.instance_exec(ar_object, associated_record_from_params, &section.dynamic_fields)
        end
      end

      def show_field(ar_object, field)
        return show_widget(ar_object, field) unless field.is_a?(Catalyst::Models::Field)
        return unless field.display_if.call(ar_object)

        begin
          content_tag(:div, {class: "card-info"}.merge(ct_field_attributes(field))) do
            concat show_field_label(ar_object, field) if field.label
            concat value_with_prefix_and_suffix(ar_object, field)
          end
        rescue => e
          content_tag(:div, {class: "card-info"}.merge(ct_field_attributes(field))) do
            concat show_field_label(ar_object, field) if field.label
            concat capture_field_error(e, ar_object, field.field_name)
          end
        end
      end

      def show_widget(ar_object, field)
        return unless field.display_if.call(ar_object)

        case field
        when Catalyst::Models::Alert
          create_alerts([field], ar_object)
        when Catalyst::Models::MetricCard
          render_metric(ar_object, field.data_source, field.title, field.description, align: field.align)
        when Catalyst::Models::Chart
          render_chart(ar_object, field.data_source, field.title, field.description, field.chart_type, field.builder_attrs)
        when Catalyst::Models::Table
          render_table(ar_object, field)
        end
      end

      def show_widgets(ar_object, widgets)
        widgets.filter_map do |widget|
          next unless widget.display_if.call(ar_object)

          content_tag(:div, class: widget.try(:col_size).present? ? "col-#{widget.col_size}" : "col") do
            content_tag(:div, class: "card-info") do
              show_widget(ar_object, widget)
            end
          end
        end.join.html_safe
      end

      def show_rows(ar_object, rows, col_size: nil)
        rows.map do |row|
          if row.widgets.present?
            show_row_widgets(ar_object, row)
          else
            show_row_fields(ar_object, row, col_size:)
          end
        end.join.html_safe
      end

      def show_row_fields(ar_object, row, col_size: nil)
        content_tag(:div, class: "row mb-3 gap-3") do
          row.row_fields.filter_map do |field|
            next unless field.display_if.call(ar_object)

            content_tag(:div, class: col_size.present? ? "col-#{field.col_size}" : "col") do
              content_tag(:div, {class: "card-info"}.merge(ct_field_attributes(field))) do
                concat show_field_label(ar_object, field) if field.label
                concat value_with_prefix_and_suffix(ar_object, field)
              end
            end
          end.join.html_safe
        end
      end

      def show_row_widgets(ar_object, row)
        content_tag(:div, class: "row mb-3") do
          row.widgets.filter_map do |widget|
            next unless widget.display_if.call(ar_object)

            content_tag(:div, class: widget.try(:col_size).present? ? "col-#{widget.col_size}" : "col") do
              content_tag(:div, class: "card-info") do
                concat(show_widget(ar_object, widget))
              end
            end
          end.join.html_safe
        end
      end

      def create_alerts(alerts, ar_object, alert_class: nil)
        content_tag(:div, class: "ct-alert #{alert_class}") do
          safe_join(alerts.map { |alert| create_alert(alert, ar_object) })
        end
      end

      def create_alert(alert, ar_object)
        return unless alert.display_if.call(ar_object)

        return render partial: alert.partial, locals: alert.partial_locals if alert.partial

        render Catalyst::UI::Alert::Component.from_model(alert)
      end

      def show_field_label(ar_object, field)
        content_tag(:div, class: "card-info__label") do
          field_label = if field.label_method.present?
            send(field.label_method, ar_object, field.field_name).to_s
          elsif field.label.present?
            field.label.to_s
          elsif field.association_type.to_s == "polymorphic"
            ar_object.send(field.association_name).class.to_s.titleize
          else
            field.field_name.to_s.titleize
          end
          safe_i18n_key?(field_label) ? I18n.t(field_label, default: field_label) : field_label
        end
      end

      def value_with_prefix_and_suffix(ar_object, field)
        value = inline_editable_field(ar_object, field, for_show_page: true)
        content_tag(:div, class: "card-info__description cell-content-wrapper",
          data: {field_type: field.field_type || "string", copy_format: field.copy_format}.compact) do
          concat field.prefix
          concat value
          concat field.suffix
          concat copy_to_clipboard_button if display_copy_button?(field, ar_object)
        end
      end

      def attachment_with_preview(attachment, field, custom_class = nil, for_card_index: false)
        image_content = if attachment.content_type.include?("image")
          image_tag(attachment.variant(resize_to_fill: [field.width, field.height]),
            height: field.height, width: field.width, class: "rounded #{custom_class}")
        else
          image_tag(Catalyst::FILE_NOT_AVAILABLE_IMAGE_PATH,
            height: field.height, width: field.width, class: "rounded ct-file-placeholder #{custom_class}")
        end
        if for_card_index
          image_content
        else
          content_tag(:a, image_content, href: attachment.url, target: "_blank", data: {turbo_frame: "_top"})
        end
      end

      def show_attachment_value(ar_object, field)
        return unless ar_object.send(field.field_name).attached?

        if has_one_image_attached?(ar_object, field)
          content_tag :a, href: ar_object.send(field.field_name).url, target: "_blank", data: {turbo_frame: "_top"} do
            ar_object.send(field.field_name).filename.to_s
          end
        elsif has_many_image_attached?(ar_object, field)
          ar_object.send(field.field_name).map do |asset|
            content_tag(:div) do
              content_tag :a, href: asset.url, target: "_blank", data: {turbo_frame: "_top"} do
                asset.filename.to_s
              end
            end
          end.join("\n").html_safe
        end
      end

      def find_field_name(field, association_name)
        key = association_name.to_sym
        field.field_name.find { |hash| hash.key?(key) }&.fetch(key)
      end

      def has_one_image_attached?(ar_object, field)
        ar_object.send(field.field_name).class.name.include?("One")
      end

      def has_many_image_attached?(ar_object, field)
        ar_object.send(field.field_name).class.name.include?("Many")
      end

      def safe_i18n_key?(key)
        return false unless key.is_a?(String)
        return false if key.blank?
        return false if key.length == 1 && key.match?(/[^\w]/)
        return false if key.include?(".")
        return false if key.start_with?("_") || key.end_with?("_")
        return false unless key.match?(/\A[a-zA-Z0-9_]+\z/)

        true
      end

      def format_boolean_value(value)
        return nil if value.nil?

        value ? "Yes" : "No"
      end

      def resolve_field_attribute(record, field, attribute)
        value = field.send(attribute)
        if value.is_a?(Symbol)
          send(value, record, field.field_name)
        elsif value.is_a?(Proc)
          value.call(record)
        else
          value
        end
      end
    end
  end
end
