module CmAdmin
  module ViewHelpers
    module FieldDisplayHelper
      include CmAdmin::Models::Utils::CopyableHelper

      ALERT_ICON_CLASSES = {
        warning: 'fa fa-triangle-exclamation',
        danger: 'fa fa-exclamation-circle',
        success: 'fa fa-circle-check'
      }.freeze

      def display_copy_button?(field, ar_object)
        return false unless copyable_enabled?(field, ar_object)

        field_value = get_field_value(ar_object, field)
        content_to_copy?(field_value)
      end

      def copy_to_clipboard_button
        content_tag(:button, class: 'cell-copy-btn', type: 'button',
                             data: { controller: 'copy', action: 'click->copy#copy', bs_toggle: 'tooltip',
                                     bs_placement: 'top', bs_title: 'Copy text' },
                             'aria-label': 'Copy text') do
          content_tag(:i, '', class: 'fa-regular fa-copy')
        end
      end

      def show_field_value(ar_object, field, for_export: false, for_card_index: false)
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
          content_tag(:div, ar_object.send(field.field_name).to_s.html_safe, class: 'lexxy-content')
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
          content_tag :a, href: link, target: '_blank', data: { turbo_frame: "_top" } do
            link_text&.html_safe.presence || link
          end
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
          status_value = ar_object.send(field.field_name.to_s).to_s.to_sym
          badge_class = field.badge_class[status_value].to_s
          badge_helper_text = field.badge_helper_texts[status_value].to_s
          badge_class = 'cm-badge-gray' if badge_class.blank?

          content_tag :div, class: 'd-flex align-items-center gap-1' do
            concat content_tag(:span, status_value.to_s.titleize.upcase, class: "status-tag #{badge_class}")
            concat cm_info_tooltip(badge_helper_text)
          end
        when :color_picker
          color = ar_object.send(field.field_name)
          return unless color.present?

          content_tag :div, class: 'd-flex flex-wrap gap-2 align-items-center' do
            concat content_tag(:div, '', class: 'color-shade-box', style: "background-color: #{color}")
            concat content_tag(:span, " #{color}")
          end
        when :attachment
          show_attachment_value(ar_object, field)
        when :drawer
          content_tag :div, class: 'd-flex' do
            concat content_tag(:div, ar_object.send(field.field_name).to_s, class: 'text-ellipsis')
            concat content_tag(:div, 'View', class: 'drawer-btn')
          end
        when :image
          attachment = ar_object.send(field.field_name)
          content_tag(:div, class: 'd-flex') do
            if attachment.attached?
              if has_one_image_attached?(ar_object, field)
                attachment_with_preview(attachment, field, for_card_index:)
              elsif has_many_image_attached?(ar_object, field)
                attachment.map do |asset|
                  attachment_with_preview(asset, field, 'mr-1', for_card_index:)
                end.join("\n").html_safe
              end
            else
              image_tag('https://cm-admin.s3.ap-south-1.amazonaws.com/gem_static_assets/image_not_available.png', height: field.height,
                                                                                                                  width: field.width)
            end
          end
        when :association
          associated_record = ar_object.send(field.association_name)
          return unless associated_record.present?

          association_name = associated_record.class.to_s.underscore

          field_name = if field.association_type.to_s == 'polymorphic'
                         find_field_name(field, association_name)
                       else
                         field.field_name
                       end

          display_text = associated_record.send(field_name)
          cm_model = CmAdmin::Model.find_by(name: associated_record.class.name)
          return display_text unless is_show_action_available(cm_model, associated_record)

          link_to(display_text,
                  cm_admin.send("cm_show_#{association_name}_path", associated_record),
                  target: '_blank', data: { turbo_frame: "_top" })
        end
      rescue StandardError => e
        capture_field_error(e, ar_object, field.field_name)
      end

      def safe_first_column_field_text(ar_object, column)
        ar_object.send(column.field_name).presence
      rescue StandardError => e
        capture_field_error(e, ar_object, column.field_name)
      end

      private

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

      def cm_info_tooltip(helper_text)
        return unless helper_text.present?

        content_tag(:span, content_tag(:i, '', class: 'fa-regular fa-circle-info'),
                    class: 'status-helper-icon',
                    data: { bs_toggle: 'tooltip', bs_placement: 'top', bs_title: helper_text,
                            bs_trigger: 'hover focus', bs_container: 'body' })
      end

      def capture_field_error(err, ar_object, field_name)
        Airbrake.notify(err, context: { model: ar_object.class.name, field: field_name, record_id: ar_object.try(:id) })

        content_tag(:span, 'ERR: Contact Support', class: 'text-danger', title: err.message)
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
      rescue StandardError
        nil
      end

      def evaluate_dynamic_fields(section, ar_object)
        return unless section.dynamic_fields.present?

        section.section_fields = []
        section.widgets = []
        associated_record = params['associated_class']&.classify&.constantize&.find_by(id: params['associated_id'])
        section.instance_exec(ar_object, associated_record, &section.dynamic_fields)
      end

      def show_field(ar_object, field)
        return show_widget(ar_object, field) unless field.is_a?(CmAdmin::Models::Field)
        return unless field.display_if.call(ar_object)

        begin
          content_tag(:div, class: 'card-info') do
            concat show_field_label(ar_object, field) if field.label
            concat value_with_prefix_and_suffix(ar_object, field)
          end
        rescue StandardError => e
          content_tag(:div, class: 'card-info') do
            concat show_field_label(ar_object, field) if field.label
            concat capture_field_error(e, ar_object, field.field_name)
          end
        end
      end

      def show_widget(ar_object, field)
        return unless field.display_if.call(ar_object)

        case field
        when CmAdmin::Models::Alert
          create_alerts([field], ar_object)
        when CmAdmin::Models::MetricCard
          render_metric(ar_object, field.field_name, field.title, field.description)
        when CmAdmin::Models::Chart
          render_chart(ar_object, field.field_name, field.title, field.description, field.chart_type, field.chart_attrs)
        when CmAdmin::Models::Table
          render_table(ar_object, field)
        end
      end

      def show_widgets(ar_object, widgets)
        widgets.map do |widget|
          next unless widget.display_if.call(ar_object)

          content_tag(:div, class: widget.try(:col_size).present? ? "col-#{widget.col_size}" : 'col') do
            content_tag(:div, class: 'card-info') do
              show_widget(ar_object, widget)
            end
          end
        end.compact.join.html_safe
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
        content_tag(:div, class: 'row mb-2 gap-2') do
          row.row_fields.map do |field|
            next unless field.display_if.call(ar_object)

            content_tag(:div, class: col_size.present? ? "col-#{field.col_size}" : 'col') do
              content_tag(:div, class: 'card-info') do
                concat show_field_label(ar_object, field) if field.label
                concat value_with_prefix_and_suffix(ar_object, field)
              end
            end
          end.compact.join.html_safe
        end
      end

      def show_row_widgets(ar_object, row)
        content_tag(:div, class: 'row mb-2') do
          row.widgets.map do |widget|
            next unless widget.display_if.call(ar_object)

            content_tag(:div, class: widget.try(:col_size).present? ? "col-#{widget.col_size}" : 'col') do
              content_tag(:div, class: 'card-info') do
                concat(show_widget(ar_object, widget))
              end
            end
          end.compact.join.html_safe
        end
      end

      def create_alerts(alerts, ar_object, alert_class: nil)
        content_tag(:div, class: "cm-alert #{alert_class}") do
          safe_join(alerts.map { |alert| create_alert(alert, ar_object) })
        end
      end

      def create_alert(alert, ar_object)
        return unless alert.display_if.call(ar_object)

        return render partial: alert.partial, locals: alert.partial_locals if alert.partial

        icon_class = alert.icon_name.presence || ALERT_ICON_CLASSES.fetch(alert.type, 'fa fa-circle-info')
        render partial: 'cm_admin/main/alert_banner', locals: { alert: alert, icon_class: icon_class }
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
        value = show_field_value(ar_object, field)
        content_tag(:div, class: 'card-info__description cell-content-wrapper',
                          data: { field_type: field.field_type || 'string', copy_format: field.copy_format }.compact) do
          concat field.prefix
          concat value
          concat field.suffix
          concat copy_to_clipboard_button if display_copy_button?(field, ar_object)
        end
      end

      def attachment_with_preview(attachment, field, custom_class = nil, for_card_index: false)
        image_content = if attachment.content_type.include?('image')
                          image_tag(attachment.variant(resize_to_fill: [field.width, field.height]),
                                    height: field.height, width: field.width, class: "rounded #{custom_class}")
                        else
                          image_tag('https://cm-admin.s3.ap-south-1.amazonaws.com/gem_static_assets/image_not_available.png',
                                    height: field.height, width: field.width, class: "rounded #{custom_class}")
                        end
        if for_card_index
          image_content
        else
          content_tag(:a, image_content, href: attachment.url, target: '_blank', data: { turbo_frame: "_top" })
        end
      end

      def show_attachment_value(ar_object, field)
        return unless ar_object.send(field.field_name).attached?

        if has_one_image_attached?(ar_object, field)
          content_tag :a, href: ar_object.send(field.field_name).url, target: '_blank', data: { turbo_frame: "_top" } do
            ar_object.send(field.field_name).filename.to_s
          end
        elsif has_many_image_attached?(ar_object, field)
          ar_object.send(field.field_name).map do |asset|
            content_tag(:div) do
              content_tag :a, href: asset.url, target: '_blank', data: { turbo_frame: "_top" } do
                asset.filename.to_s
              end
            end
          end.join("\n").html_safe
        end
      end

      def find_field_name(field, association_name)
        field.field_name.each do |hash|
          return hash[association_name.to_sym] if hash.key?(association_name.to_sym)
        end
      end

      def has_one_image_attached?(ar_object, field)
        ar_object.send(field.field_name).class.name.include?('One')
      end

      def has_many_image_attached?(ar_object, field)
        ar_object.send(field.field_name).class.name.include?('Many')
      end

      def safe_i18n_key?(key)
        return false unless key.is_a?(String)
        return false if key.blank?
        return false if key.length == 1 && key.match?(/[^\w]/)
        return false if key.include?('.')
        return false if key.start_with?('_') || key.end_with?('_')
        return false unless key.match?(/\A[a-zA-Z0-9_]+\z/)

        true
      end

      def format_boolean_value(value)
        return nil if value.nil?

        value ? 'Yes' : 'No'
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
