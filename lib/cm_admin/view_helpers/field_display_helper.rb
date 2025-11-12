module CmAdmin
  module ViewHelpers
    module FieldDisplayHelper
      ALERT_ICON_CLASSES = {
        warning: 'fa fa-triangle-exclamation',
        danger: 'fa fa-exclamation-circle',
        success: 'fa fa-circle-check'
      }.freeze

      def show_field(ar_object, field)
        return create_alerts([field], ar_object) if field.is_a?(CmAdmin::Models::Alert)
        return unless field.display_if.call(ar_object)

        content_tag(:div, class: 'card-info') do
          concat show_field_label(ar_object, field) if field.label
          concat value_with_prefix_and_suffix(ar_object, field)
        end
      end

      def show_rows(ar_object, rows, col_size: nil)
        rows.map do |row|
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
        end.join.html_safe
      end

      def create_alerts(alerts, ar_object, alert_class: nil)
        content_tag(:div, class: "cm-alert #{alert_class}") do
          safe_join(alerts.map { |alert| create_alert(alert, ar_object) })
        end
      end

      def create_alert(alert, ar_object)
        return unless alert.display_if.call(ar_object)

        return render partial: alert.partial if alert.partial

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
          I18n.t(field_label, default: field_label)
        end
      end

      def value_with_prefix_and_suffix(ar_object, field)
        value = show_field_value(ar_object, field)
        content_tag(:div, class: "card-info__description") do
          concat field.prefix
          concat value
          concat field.suffix
        end
      end

      def show_field_value(ar_object, field, for_export: false)
        field_type = field.field_type || :string
        case field_type
        when :integer
          value = ar_object.send(field.field_name)
          format_number_by_region(value)
        when :decimal
          value = ar_object.send(field.field_name)
          format_number_by_region(value, precision: field.precision) if value
        when :string
          ar_object.send(field.field_name).to_s
        when :datetime
          field_value = ar_object.send(field.field_name)
          return unless field_value.present?

          field_value = DateTime.parse(field_value.to_s)
          if for_export
            field_value.strftime("%Y-%m-%d %H:%M:%S %Z")
          else
            local_time(field_value, field.format || "%b %-d, %Y, %-l:%M %p")
          end
        when :date
          return unless ar_object.send(field.field_name).present?

          field_value = Date.parse(ar_object.send(field.field_name).to_s)
          field_value.strftime(field.format || "%b %-d, %Y").to_s
        when :text
          ar_object.send(field.field_name)
        when :rich_text
          sanitize ar_object.send(field.field_name).to_s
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
          content_tag :a, href: link, target: '_blank' do
            link_text&.html_safe.presence || link
          end
        when :enum
          ar_object.send(field.field_name).to_s.titleize
        when :tag
          tag_class = field.tag_class[ar_object.send(field.field_name.to_s).to_s.to_sym].to_s
          tag_class = 'neutral' if tag_class.blank?
          content_tag :span, class: "status-tag #{tag_class}" do
            ar_object.send(field.field_name).to_s.titleize.upcase
          end
        when :color_picker
          color = ar_object.send(field.field_name)
          return unless color.present?

          content_tag :div, class: 'd-flex flex-wrap gap-2 align-items-center' do
            concat content_tag(:div, '', class: 'color-shade-box') do
              content_tag(:div, '', class: 'color-shade', style: "background-color: #{color}")
            end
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
                attachment_with_preview(attachment, field)
              elsif has_many_image_attached?(ar_object, field)
                attachment.map do |asset|
                  attachment_with_preview(asset, field, 'mr-1')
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

          link_to(associated_record.send(field_name),
                  cm_admin.send("cm_show_#{association_name}_path", associated_record),
                  target: '_blank')
        end
      end

      def attachment_with_preview(attachment, field, custom_class = nil)
        content_tag :a, href: attachment.url, target: '_blank' do
          if attachment.content_type.include?('image')
            image_tag(attachment.variant(resize_to_fill: [field.width, field.height]), height: field.height,
                                                                                       width: field.width,
                                                                                       class: "rounded #{custom_class}")
          else
            image_tag('https://cm-admin.s3.ap-south-1.amazonaws.com/gem_static_assets/image_not_available.png', height: field.height,
                                                                                                                width: field.width,
                                                                                                                class: "rounded #{custom_class}")
          end
        end
      end

      def number_format_region
        PLATFORM_SETTINGS['number-format'].presence || 'us'
      end

      def format_number_by_region(value, precision: nil)
        return '' if value.nil?

        # Build a normalized numeric string first (preserve trailing zeros for decimals)
        numeric_string =
          if precision.nil?
            value.to_s
          else
            # Use sprintf to preserve trailing zeros at the requested precision
            sprintf("%.#{precision}f", value.to_f.round(precision))
          end

        case number_format_region
        when 'in'
          format_indian_grouping(numeric_string)
        else
          # Fallback/default to US-style grouping using Rails helper
          number_with_delimiter(numeric_string)
        end
      end

      def format_indian_grouping(num_str)
        return num_str unless num_str.present?

        s = num_str.to_s.strip
        sign = ''
        if s.start_with?('-', '+')
          sign = s[0]
          s = s[1..-1]
        end

        int_part, frac_part = s.split('.', 2)
        int_part = int_part.delete(',') # safety: remove any existing delimiters

        grouped_int =
          if int_part.length <= 3
            int_part
          else
            last3 = int_part[-3, 3]
            rest = int_part[0...-3]
            groups = []
            while rest.length > 2
              groups.unshift(rest[-2, 2])
              rest = rest[0...-2]
            end
            groups.unshift(rest) if rest.length.positive?
            (groups + [last3]).reject(&:blank?).join(',')
          end

        sign + grouped_int + (frac_part.present? ? ".#{frac_part}" : "")
      end

      def show_attachment_value(ar_object, field)
        return unless ar_object.send(field.field_name).attached?

        if has_one_image_attached?(ar_object, field)
          content_tag :a, href: ar_object.send(field.field_name).url, target: '_blank' do
            ar_object.send(field.field_name).filename.to_s
          end
        elsif has_many_image_attached?(ar_object, field)
          ar_object.send(field.field_name).map do |asset|
            content_tag(:div) do
              content_tag :a, href: asset.url, target: '_blank' do
                asset.filename.to_s
              end
            end
          end.join("\n").html_safe
        end
      end

      def find_field_name(field, association_name)
        field.field_name.each do |hash|
          return hash[association_name.to_sym] if hash.has_key?(association_name.to_sym)
        end
      end

      def has_one_image_attached?(ar_object, field)
        ar_object.send(field.field_name).class.name.include?('One')
      end

      def has_many_image_attached?(ar_object, field)
        ar_object.send(field.field_name).class.name.include?('Many')
      end
    end
  end
end
