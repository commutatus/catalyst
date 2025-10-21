module CmAdmin
  module ViewHelpers
    module FormFieldHelper
      def input_field_for_column(form_obj, cm_field, is_required: nil)
        return unless cm_field.display_if.call(form_obj.object)

        value = field_value_generator(form_obj, cm_field)
        is_required = is_field_presence_validated?(form_obj, cm_field) if is_required.nil?
        is_invalid = form_obj.object.errors[cm_field.field_name].present?
        additional_class = is_required ? "required" : ""
        additional_class += " is-invalid" if is_invalid
        target_action = @model.available_actions.select { |x| x.name == cm_field.target[:action_name].to_s }.first if cm_field.target.present?
        send("cm_#{cm_field.input_type}_field", form_obj, cm_field, value, additional_class, target_action, cm_field.ajax_url)
      end

      def cm_integer_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.text_field cm_field.field_name,
                            merge_wrapper_options(
                              {
                                class: "field-control #{additional_class}",
                                disabled: cm_field.disabled.call(form_obj.object),
                                value:,
                                placeholder: cm_field.placeholder,
                                data: { behaviour: "integer-only", cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                              }, cm_field.html_attrs
                            )
      end

      def cm_decimal_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.text_field cm_field.field_name,
                            merge_wrapper_options({
                                                    class: "field-control #{additional_class}",
                                                    disabled: cm_field.disabled.call(form_obj.object),
                                                    value:,
                                                    placeholder: cm_field.placeholder,
                                                    data: { behaviour: "decimal-only", cm_id: cm_field.field_name,
                                                            cm_required: cm_field.is_required }
                                                  }, cm_field.html_attrs)
      end

      def cm_string_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.text_field cm_field.field_name,
                            merge_wrapper_options(
                              {
                                class: "field-control #{additional_class}",
                                disabled: cm_field.disabled.call(form_obj.object),
                                value:,
                                placeholder: cm_field.placeholder,
                                data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                              }, cm_field.html_attrs
                            )
      end

      def cm_color_picker_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.text_field cm_field.field_name,
                            merge_wrapper_options(
                              {
                                class: "field-control form-control-color #{additional_class}",
                                disabled: cm_field.disabled.call(form_obj.object),
                                value:,
                                placeholder: cm_field.placeholder,
                                type: "color",
                                data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                              }, cm_field.html_attrs
                            )
      end

      def cm_phone_field(form_obj, cm_field, value, required_class, _target_action, _ajax_url)
        form_obj.telephone_field cm_field.field_name,
                                 merge_wrapper_options(
                                   {
                                     class: "field-control #{required_class}",
                                     disabled: cm_field.disabled.call(form_obj.object),
                                     value:,
                                     placeholder: cm_field.placeholder,
                                     data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                                   }, cm_field.html_attrs
                                 )
      end

      #  For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def cm_switch_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        content_tag :div, class: "form-check form-switch" do
          switch_id = "#{form_obj.object_name}_#{cm_field.field_name}"
          concat form_obj.check_box cm_field.field_name,
                                    merge_wrapper_options(
                                      {
                                        class: "field-control form-check-input #{additional_class}",
                                        id: switch_id,
                                        disabled: cm_field.disabled.call(form_obj.object),
                                        role: "switch",
                                        data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required },
                                        checked: value.presence
                                      }, cm_field.html_attrs
                                    )
          concat content_tag(:label, cm_field.label, class: "cm-switch-label", for: switch_id)
        end
      end

      def cm_custom_string_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        text_field_tag cm_field.html_attrs[:name] || cm_field.field_name,
                       value,
                       merge_wrapper_options(
                         {
                           value:,
                           class: "field-control #{additional_class}",
                           disabled: cm_field.disabled.call(form_obj.object),
                           placeholder: cm_field.placeholder,
                           data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                         }, cm_field.html_attrs
                       )
      end

      def cm_single_select_field(form_obj, cm_field, value, additional_class, target_action, ajax_url)
        class_name = ajax_url.present? ? "select-2-ajax" : "select-2"
        form_obj.select cm_field.field_name, options_for_select(select_collection_value(form_obj.object, cm_field), value),
                        { include_blank: cm_field.placeholder },
                        merge_wrapper_options(
                          {
                            class: "field-control #{additional_class} #{class_name}",
                            disabled: cm_field.disabled.call(form_obj.object),
                            data: {
                              field_name: cm_field.field_name,
                              field_type: "linked-field",
                              target_action: target_action&.name,
                              target_url: target_action&.name ? cm_admin.send("cm_#{target_action&.name}_#{@model.name.underscore}_path") : "",
                              ajax_url:,
                              cm_id: cm_field.field_name,
                              cm_required: cm_field.is_required,
                              cm_helper_method: cm_field.helper_method&.to_s
                            }
                          }, cm_field.html_attrs
                        )
      end

      def cm_custom_single_select_field(form_obj, cm_field, _value, additional_class, target_action, _ajax_url)
        select_tag cm_field.html_attrs[:name] || cm_field.field_name,
                   options_for_select(select_collection_value(form_obj.object, cm_field)),
                   { include_blank: cm_field.placeholder },
                   merge_wrapper_options(
                     {
                       class: "field-control #{additional_class} select-2",
                       disabled: cm_field.disabled.call(form_obj.object),
                       data: {
                         field_name: cm_field.field_name,
                         field_type: "linked-field",
                         target_action: target_action&.name,
                         target_url: target_action&.name ? cm_admin.send("cm_#{target_action&.name}_#{@model.name.underscore}_path") : "",
                         cm_id: cm_field.field_name,
                         cm_required: cm_field.is_required,
                         cm_helper_method: cm_field.helper_method&.to_s
                       }
                     }, cm_field.html_attrs
                   )
      end

      def cm_multi_select_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.select cm_field.field_name,
                        options_for_select(select_collection_value(form_obj.object, cm_field), value),
                        {},
                        merge_wrapper_options(
                          {
                            class: "field-control #{additional_class} select-2",
                            disabled: cm_field.disabled.call(form_obj.object), multiple: true,
                            data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required, cm_helper_method: cm_field.helper_method&.to_s }
                          }, cm_field.html_attrs
                        )
      end

      def cm_date_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        date_id = "#{form_obj.object_name}_#{cm_field.field_name}"
        form_obj.text_field cm_field.field_name,
                            merge_wrapper_options(
                              {
                                class: "field-control #{additional_class}",
                                id: date_id,
                                disabled: cm_field.disabled.call(form_obj.object),
                                value: value.instance_of?(String) ? DateTime.parse(value).strftime("%d-%m-%Y") : value&.strftime("%d-%m-%Y"),
                                placeholder: cm_field.placeholder,
                                autocomplete: "off",
                                data: { behaviour: "date-only", cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                              }, cm_field.html_attrs
                            )
      end

      def cm_custom_date_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        date_id = "#{form_obj.object_name}_#{cm_field.field_name}"
        text_field_tag cm_field.html_attrs[:name] || cm_field.field_name, value&.strftime("%d-%m-%Y"),
                       merge_wrapper_options(
                         {
                           class: "field-control #{additional_class}",
                           id: date_id,
                           disabled: cm_field.disabled.call(form_obj.object),
                           value: value&.strftime("%d-%m-%Y"),
                           placeholder: cm_field.placeholder,
                           autocomplete: "off",
                           data: { behaviour: "date-only", cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                         }, cm_field.html_attrs
                       )
      end

      def cm_date_time_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        datetime_id = "#{form_obj.object_name}_#{cm_field.field_name}"
        value = if value.present? && value.instance_of?(String)
                  DateTime.parse(value)
                else
                  value
                end
        form_obj.text_field cm_field.field_name,
                            merge_wrapper_options(
                              {
                                class: "field-control #{additional_class}",
                                id: datetime_id,
                                disabled: cm_field.disabled.call(form_obj.object),
                                value: value&.strftime("%d-%m-%Y %H:%M"),
                                placeholder: cm_field.placeholder,
                                autocomplete: "off",
                                data: { behaviour: "date-time", cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                              }, cm_field.html_attrs
                            )
      end

      def cm_text_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.text_area cm_field.field_name,
                           merge_wrapper_options(
                             {
                               class: "field-control #{additional_class}",
                               placeholder: cm_field.placeholder,
                               value: value,
                               data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                             }, cm_field.html_attrs
                           )
      end

      def cm_rich_text_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        form_obj.rich_text_area cm_field.field_name,
                                merge_wrapper_options(
                                  {
                                    class: "field-control #{additional_class}",
                                    placeholder: cm_field.placeholder,
                                    data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required },
                                    value:
                                  }, cm_field.html_attrs
                                )
      end

      def cm_single_file_upload_field(form_obj, cm_field, _value, additional_class, _target_action, _ajax_url)
        content_tag(:div, data: { 'field-type': "single_file_upload" }) do
          concat attachment_list(form_obj, cm_field, _value, additional_class, _target_action)
          concat form_obj.file_field cm_field.field_name,
                                     merge_wrapper_options(
                                       {
                                         class: "field-control #{additional_class} #{form_obj.object.send(cm_field.field_name).attached? ? 'hidden' : ''}",
                                         disabled: cm_field.disabled.call(form_obj.object),
                                         data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                                       }, cm_field.html_attrs
                                     )
        end
      end

      def cm_multi_file_upload_field(form_obj, cm_field, _value, additional_class, _target_action, _ajax_url)
        content_tag(:div, data: { 'field-type': "multi_file_upload" }) do
          concat attachment_list(form_obj, cm_field, _value, additional_class, _target_action)
          concat form_obj.file_field cm_field.field_name,
                                     merge_wrapper_options(
                                       {
                                         multiple: true, class: "field-control #{additional_class}}",
                                         disabled: cm_field.disabled.call(form_obj.object),
                                         data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                                       }, cm_field.html_attrs
                                     )
        end
      end

      # For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def cm_check_box_field(form_obj, cm_field, value, additional_class, target_action, _ajax_url)
        content_tag :div, class: "form-check" do
          checkbox_id = "#{form_obj.object_name}_#{cm_field.field_name}"
          concat form_obj.check_box cm_field.field_name,
                                    merge_wrapper_options(
                                      {
                                        class: "form-check-input #{additional_class} #{target_action.present? ? 'linked-field-request' : ''}",
                                        id: checkbox_id,
                                        disabled: cm_field.disabled.call(form_obj.object),
                                        data: {
                                          field_name: cm_field.field_name,
                                          target_action: target_action&.name,
                                          target_url: target_action&.name ? cm_admin.send("cm_#{target_action&.name}_#{@model.name.underscore}_path") : "",
                                          cm_id: cm_field.field_name,
                                          cm_required: cm_field.is_required
                                        },
                                        checked: value.presence
                                      }, cm_field.html_attrs
                                    )
          concat content_tag(:label, cm_field.label, class: "cm-checkbox-label", for: checkbox_id)
        end
      end

      def cm_checkbox_group_field(form_obj, cm_field, value, additional_class, _target_action, _ajax_url)
        checkbox_options = select_collection_value(form_obj.object, cm_field)
        content_tag :div do
          concat form_obj.text_field cm_field.field_name, name: "#{@model.name.underscore}[#{cm_field.field_name}][]",
                                                          value: nil, hidden: true
          checkbox_options.each do |option_key, option_value|
            is_checked = value.include?(option_value)
            concat format_check_box(option_value || option_key, option_key, form_obj, cm_field, additional_class, is_checked)
          end
        end
      end

      def cm_radio_button_field(form_obj, cm_field, value, _additional_class, _target_action, _ajax_url)
        radio_button_options = select_collection_value(form_obj.object, cm_field)
        content_tag :div do
          radio_button_options.each do |option_key, option_value|
            concat format_radio_option(option_value || option_key, option_key, cm_field, form_obj, value)
          end
        end
      end

      def cm_radio_button_group_field(form_obj, cm_field, value, _additional_class, _target_action, _ajax_url)
        radio_button_options = select_collection_value(form_obj.object, cm_field)
        content_tag :div, class: "btn-group", role: "group" do
          radio_button_options.each do |option_key, option_value|
            format_radio_button_group_option(option_value || option_key, option_key, cm_field, form_obj, value)
          end
        end
      end

      def cm_hidden_field(form_obj, cm_field, value, _additional_class, _target_action, _ajax_url)
        form_obj.hidden_field cm_field.field_name,
                              merge_wrapper_options(
                                {
                                  value:,
                                  name: cm_field.html_attrs[:name] || "#{form_obj.object_name}[#{cm_field.field_name}]",
                                  data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                                }, cm_field.html_attrs
                              )
      end

      def cm_email_field(form_obj, cm_field, value, required_class, _target_action, _ajax_url)
        form_obj.email_field cm_field.field_name,
                                 merge_wrapper_options(
                                   {
                                     class: "field-control email #{required_class}",
                                     disabled: cm_field.disabled.call(form_obj.object),
                                     value:,
                                     placeholder: cm_field.placeholder,
                                     data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                                   }, cm_field.html_attrs
                                 )
      end

      ### HELPER METHOD ###

      def field_value_generator(form_obj, cm_field)
        if params.dig(*extract_symbols(form_obj.object_name).prepend(:cm_pf).append(cm_field.field_name)).present?
          params.dig(*extract_symbols(form_obj.object_name).prepend(:cm_pf).append(cm_field.field_name))
        elsif cm_field.default_value.present?
          fetch_default_value(form_obj, cm_field)
        elsif cm_field.input_type.to_s.include?("custom")
          nil
        else
          form_obj.object.send(cm_field.field_name)
        end
      end

      # Extracts symbols from the input string.
      # Converts the draft_order[draft_order_product_attributes][property_ids][] string to [:draft_order_product_attributes] removes th draft_order by dropping it
      # At line 324 it is prepended with :cm_pf, [:cm_pf, :draft_order_product_attributes]
      # and appended with the field name, e.g., [:cm_pf, :draft_order_product_attributes, :property_ids].
      def extract_symbols(input)
        input.scan(/\w+/).map(&:to_sym).drop(1) # Drop the first symbol which is usually the model name
      end

      def fetch_default_value(form_obj, cm_field)
        if cm_field.default_value.is_a?(Symbol)
          send(cm_field.default_value, form_obj.object, cm_field.field_name)
        elsif cm_field.default_value.is_a?(Proc)
          cm_field.default_value.call(form_obj.object)
        else
          cm_field.default_value
        end
      end

      def attachment_list(form_obj, cm_field, _value, _additional_class, _target_action)
        attached = form_obj.object.send(cm_field.field_name)
        attachment_name = "#{form_obj.object_name}_#{cm_field.field_name}_attachments"
        return if defined?(::Paperclip) && attached.instance_of?(::Paperclip::Attachment)

        content_tag(:div, data: { section: "image-preview" }) do
          if attached.class == ActiveStorage::Attached::Many
            attached.each do |attachment|
              concat attachment_with_icon(cm_field, attachment, attachment_name:)
            end
          elsif attached.attached?
            concat attachment_with_icon(cm_field, attached, attachment_name:)
          end
        end
      end

      def attachment_with_icon(cm_field, attachment, attachment_name:)
        content_tag(:div, data: { section: "destroy-attachment", ar_id: attachment.id, attachment_name: }) do
          if cm_field.image_preview
            concat(content_tag(:a, href: attachment.url, target: "_blank") do
              image_tag(attachment.url, height: 50, width: 50, class: "rounded") if attachment.content_type.include?("image")
            end)
          end

          truncated_name = attachment.filename.to_s
          truncated_name = "#{truncated_name[0..7]}...#{truncated_name[-7..-1]}" if truncated_name.length > 15
          concat content_tag(:span, truncated_name, class: "btn-link")
          if cm_field.input_type == :single_file_upload
            concat(content_tag(:button, "", class: "btn-ghost") do
              concat tag.i(class: "fa-regular fa-trash-can")
            end)
          end
        end
      end

      # Refactor: Collection argument can be removed.
      # helper_method argument will accept a method where value can be passed.
      def select_collection_value(object, cm_field)
        if cm_field.helper_method
          send(cm_field.helper_method, object, cm_field.field_name)
        elsif cm_field.collection
          cm_field.collection
        elsif object.class.defined_enums[cm_field.field_name.to_s]
          object.class.send(cm_field.field_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
        else
          []
        end
      end

      def format_check_box(val, key, form_obj, cm_field, additional_class, is_checked)
        content_tag :div, class: "form-check" do
          checkbox_id = "#{@model.name.underscore}_#{cm_field.field_name}_#{val}"
          concat check_box_tag "#{@model.name.underscore}[#{cm_field.field_name}][]", val, is_checked,
                               merge_wrapper_options(
                                 {
                                   class: "form-check-input #{additional_class}",
                                   id: checkbox_id,
                                   disabled: cm_field.disabled.call(form_obj.object),
                                   data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required }
                                 }, cm_field.html_attrs
                               )
          concat content_tag(:label, key, class: "cm-checkbox-label", for: checkbox_id)
        end
      end

      def format_radio_option(option_value, key, cm_field, form_obj, current_value)
        content_tag :div, class: "form-check" do
          radio_id = "#{form_obj.object_name}_#{cm_field.field_name}_#{option_value}"
          concat form_obj.radio_button cm_field.field_name, option_value,
                                       merge_wrapper_options(
                                         {
                                           id: radio_id,
                                           class: "form-check-input",
                                           data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required },
                                           checked: current_value == option_value
                                         }, cm_field.html_attrs
                                       )
          concat content_tag(:label, key, class: "form-check-label", for: radio_id)
        end
      end

      def format_radio_button_group_option(option_value, key, cm_field, form_obj, current_value)
        id = "#{cm_field.field_name}_#{option_value}"
        concat form_obj.radio_button cm_field.field_name, option_value,
                                     merge_wrapper_options(
                                       {
                                         id:,
                                         class: "btn-check",
                                         data: { cm_id: cm_field.field_name, cm_required: cm_field.is_required },
                                         checked: current_value == option_value
                                       }, cm_field.html_attrs
                                     )
        label_attrs = merge_wrapper_options({ class: cm_field.header_html_attrs[:class].presence || "btn btn-outline-dark btn-sm", for: id },
                                            cm_field.header_html_attrs)
        concat content_tag(:label, key, label_attrs)
      end

      def merge_wrapper_options(options, html_attrs)
        if html_attrs
          options.merge(html_attrs) do |key, oldval, newval|
            case key.to_s
            when "class"
              oldval + " " + newval
            when "data", "aria"
              oldval.merge(newval)
            else
              newval
            end
          end
        else
          options
        end
      end
    end
  end
end
