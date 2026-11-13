module CmAdmin
  module ViewHelpers
    module FormFieldHelper
      def input_field_for_column(form_obj, cm_field, is_required: nil)
        return unless call_display_if(cm_field.display_if, form_obj.object, params)

        value = field_value_generator(form_obj, cm_field)
        is_required = cm_field.required_for?(form_obj.object.class) if is_required.nil?
        is_invalid = field_error_messages(form_obj.object, cm_field.field_name).present?
        additional_class = is_required ? "required" : ""
        additional_class += " is-invalid" if is_invalid
        target_action = @model.available_actions.find { |x| x.name == cm_field.target[:action_name].to_s } if cm_field.target.present?
        send(:"cm_#{cm_field.input_type}_field", form_obj, cm_field, value, additional_class, target_action,
          cm_field.options_url)
      end

      def cm_integer_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        classes = "field-control #{additional_class}"
        data_attributes = {behaviour: "integer-only"}
        options = build_field_attributes(form_obj, cm_field, classes, {}, data_attributes, value:)

        form_obj.text_field cm_field.field_name, options
      end

      def cm_decimal_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        classes = "field-control #{additional_class}"
        data_attributes = {behaviour: "decimal-only"}
        options = build_field_attributes(form_obj, cm_field, classes, {}, data_attributes, value:)

        form_obj.text_field cm_field.field_name, options
      end

      def cm_string_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, cm_field, classes, {}, {}, value:)

        form_obj.text_field cm_field.field_name, options
      end

      def cm_color_picker_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        classes = "field-control form-control-color #{additional_class}"
        additional_attributes = {type: "color"}
        options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, {}, value:)

        form_obj.text_field cm_field.field_name, options
      end

      def cm_phone_field(form_obj, cm_field, value, required_class, _target_action, _options_url)
        classes = "field-control #{required_class}"
        options = build_field_attributes(form_obj, cm_field, classes, {}, {}, value:)
        form_obj.telephone_field cm_field.field_name, options
      end

      #  For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def cm_switch_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        content_tag :div, class: "cm-check" do
          switch_id = "#{form_obj.object_name}_#{cm_field.field_name}"
          classes = additional_class.to_s
          additional_attributes = {
            id: switch_id,
            role: "switch",
            switch: true,
            checked: value == true || %w[1 t true on].include?(value.to_s.downcase.strip)
          }
          options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, {}, add_placeholder: false)

          concat content_tag(:div, form_obj.check_box(cm_field.field_name, options), class: "switch")
          concat content_tag(:label, cm_field.label, class: "cm-switch-label", for: switch_id)
        end
      end

      def cm_custom_string_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        field_name = cm_field.html_attrs[:name] || cm_field.field_name
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, cm_field, classes, {}, {}, value:)

        text_field_tag field_name, value, options
      end

      def cm_single_select_field(form_obj, cm_field, value, additional_class, target_action, options_url)
        data_attributes = {
          field_name: cm_field.field_name,
          field_type: "linked-field",
          target_action: target_action&.name,
          target_url: target_action&.name ? ct_path(target_action&.name, @model) : "",
          select_options_url_value: options_url,
          cm_helper_method: cm_field.helper_method&.to_s,
          controller: "select",
          **select_fetch_data_attributes(form_obj, cm_field)
        }
        attrs = build_field_attributes(form_obj, cm_field, additional_class, {id: form_obj.field_id(cm_field.field_name)},
          data_attributes, add_placeholder: false)

        render CmAdmin::UI::Select::Component.new(name: form_obj.field_name(cm_field.field_name),
          options: select_collection_value(form_obj.object, cm_field, value), value:, placeholder: cm_field.placeholder, **attrs)
      end

      def cm_custom_single_select_field(form_obj, cm_field, value, additional_class, target_action, _options_url)
        field_name = cm_field.html_attrs[:name] || cm_field.field_name
        data_attributes = {
          field_name: cm_field.field_name,
          field_type: "linked-field",
          target_action: target_action&.name,
          target_url: target_action&.name ? ct_path(target_action&.name, @model) : "",
          cm_helper_method: cm_field.helper_method&.to_s,
          controller: "select"
        }
        attrs = build_field_attributes(form_obj, cm_field, additional_class, {id: sanitize_to_id(field_name)},
          data_attributes, add_placeholder: false)

        render CmAdmin::UI::Select::Component.new(name: field_name,
          options: select_collection_value(form_obj.object, cm_field), value:, placeholder: cm_field.placeholder, **attrs)
      end

      def cm_multi_select_field(form_obj, cm_field, value, additional_class, _target_action, options_url)
        data_attributes = {
          cm_helper_method: cm_field.helper_method&.to_s,
          select_options_url_value: options_url,
          controller: "select",
          **select_fetch_data_attributes(form_obj, cm_field)
        }
        attrs = build_field_attributes(form_obj, cm_field, additional_class, {id: form_obj.field_id(cm_field.field_name)},
          data_attributes, add_placeholder: false)

        render CmAdmin::UI::Select::Component.new(name: form_obj.field_name(cm_field.field_name, multiple: true),
          options: select_collection_value(form_obj.object, cm_field, value), value:, placeholder: cm_field.placeholder,
          multiple: true, **attrs)
      end

      def cm_date_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        date_id = "#{form_obj.object_name}_#{cm_field.field_name}"
        formatted_value = format_date_value(value, "%d-%m-%Y")

        classes = "field-control #{additional_class}"
        data_attributes = {behaviour: "date-only"}
        additional_attributes = {
          id: date_id,
          autocomplete: "off"
        }

        options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, data_attributes, value: formatted_value)

        content_tag(:div, class: "flatpickr-wrapper", data: {controller: "flatpickr"}) do
          concat form_obj.text_field(cm_field.field_name,
            options.merge(data: options[:data].merge("flatpickr-target": "input", flatpickr_managed: true)))
          concat content_tag(:button, content_tag(:i, "", class: "fa-regular fa-xmark"),
            type: "button",
            class: "flatpickr-clear-btn #{"hidden" if formatted_value.blank?}",
            data: {"flatpickr-target": "clearBtn", action: "flatpickr#clear"})
        end
      end

      def cm_custom_date_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        date_id = "#{form_obj.object_name}_#{cm_field.field_name}"
        field_name = cm_field.html_attrs[:name] || cm_field.field_name
        formatted_value = format_date_value(value, "%d-%m-%Y")
        classes = "field-control #{additional_class}"

        data_attributes = {behaviour: "date-only"}
        additional_attributes = {
          id: date_id,
          autocomplete: "off"
        }

        options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, data_attributes, value: formatted_value)

        text_field_tag field_name, formatted_value, options
      end

      def cm_date_time_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        datetime_id = "#{form_obj.object_name}_#{cm_field.field_name}"
        timezone_value = resolve_field_value(form_obj, cm_field, :timezone)
        user_timezone = timezone_value.to_s == "user_timezone"
        formatted_value = format_date_value(value, "%d-%m-%Y %H:%M", timezone: (timezone_value unless user_timezone))

        classes = "field-control #{additional_class}"
        additional_attributes = {
          id: datetime_id,
          autocomplete: "off"
        }
        data_attributes = {behaviour: "date-time"}
        if cm_field.timezone.present?
          data_attributes[:converted_time] = true
          if user_timezone
            data_attributes[:user_timezone] = true
          else
            data_attributes[:timezone] = timezone_value
          end
        end
        options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, data_attributes, value: formatted_value)
        options[:data]&.merge!("flatpickr-target": "input", flatpickr_managed: true)

        content_tag(:div, class: "flatpickr-wrapper", data: {controller: "flatpickr"}) do
          concat form_obj.text_field(cm_field.field_name, options)
          concat content_tag(:button, content_tag(:i, "", class: "fa-regular fa-xmark"),
            type: "button",
            class: "flatpickr-clear-btn #{"hidden" if formatted_value.blank?}",
            data: {"flatpickr-target": "clearBtn", action: "flatpickr#clear"})
        end
      end

      def cm_text_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, cm_field, classes, {}, {}, value:)

        form_obj.text_area cm_field.field_name, options
      end

      def cm_rich_text_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, cm_field, classes, {}, {}, value:)
        form_obj.rich_text_area(cm_field.field_name, options) { build_lexxy_prompt }
      end

      def cm_single_file_upload_field(form_obj, cm_field, value, additional_class, target_action, _options_url)
        data_attrs = {
          "field-type": "single_file_upload",
          controller: "single-file-upload",
          action: "dragover->single-file-upload#dragover
          dragenter->single-file-upload#dragenter
          dragleave->single-file-upload#dragleave
          drop->single-file-upload#drop"
        }

        content_tag(
          :div,
          data: data_attrs
        ) do
          classes = "field-control #{additional_class} hidden"
          input_data_attrs = cm_field.html_attrs || {}
          options = build_field_attributes(form_obj, cm_field, classes, {}, input_data_attrs, add_placeholder: false)

          concat attachment_list(form_obj, cm_field, value, additional_class, target_action,
            data_attributes: {"single-file-upload-target": "preview"})
          attached_obj = form_obj.object.send(cm_field.field_name)
          is_attached = attached_obj&.attached? && !progressive_attachment_destroy_ids.include?(attached_obj.id.to_s)
          is_disabled = cm_field.disabled.call(form_obj.object)
          concat(
            label_tag(
              cm_field.field_name,
              class: "cm-file-upload-label #{additional_class} #{"hidden" if is_attached} #{"disabled" if is_disabled}",
              for: form_obj.field_id(cm_field.field_name),
              data: {"single-file-upload-target": "label"}
            ) do
              concat content_tag(:i, "", class: "fa fa-upload upload-icon")
              concat content_tag(:span, "Click or drag to upload", class: "upload-text fg-3")
            end
          )
          options[:direct_upload] = true if respond_to?(:rails_direct_uploads_url)
          options[:data] = (options[:data] || {}).merge(
            {action: "change->single-file-upload#inputChanged", "single-file-upload-target": "input"}
          )
          concat form_obj.file_field(cm_field.field_name, options)
        end
      end

      def cm_multi_file_upload_field(form_obj, cm_field, value, additional_class, target_action, _options_url)
        data_attrs = {
          "field-type": "multi_file_upload",
          controller: "multi-file-upload",
          action: "dragover->multi-file-upload#dragover
          dragenter->multi-file-upload#dragenter
          dragleave->multi-file-upload#dragleave
          drop->multi-file-upload#drop"
        }
        content_tag(
          :div,
          data: data_attrs
        ) do
          classes = "field-control #{additional_class} hidden"
          additional_attributes = {multiple: true}
          input_data_attrs = cm_field.html_attrs || {}
          options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, input_data_attrs, add_placeholder: false)

          concat attachment_list(form_obj, cm_field, value, additional_class, target_action,
            data_attributes: {"multi-file-upload-target": "preview"})
          concat(
            label_tag(
              cm_field.field_name,
              class: "cm-file-upload-label #{additional_class} #{"disabled" if cm_field.disabled.call(form_obj.object)}",
              for: form_obj.field_id(cm_field.field_name),
              data: {"multi-file-upload-target": "label"}
            ) do
              concat content_tag(:i, "", class: "fa fa-upload upload-icon")
              concat content_tag(:span, "Click or drag to upload", class: "upload-text fg-3")
            end
          )
          options[:direct_upload] = true if respond_to?(:rails_direct_uploads_url)
          options[:data] = (options[:data] || {}).merge(
            {action: "change->multi-file-upload#inputChanged", "multi-file-upload-target": "input"}
          )
          options[:include_hidden] = false
          concat form_obj.file_field(cm_field.field_name, options)
        end
      end

      # For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def cm_check_box_field(form_obj, cm_field, value, additional_class, target_action, _options_url)
        content_tag :div, class: "cm-check" do
          checkbox_id = "#{form_obj.object_name}_#{cm_field.field_name}"
          linked_class = target_action.present? ? "linked-field-request" : ""
          classes = "check #{additional_class} #{linked_class}"

          additional_attributes = {
            id: checkbox_id,
            checked: value.presence
          }

          data_attributes = {
            field_name: cm_field.field_name,
            target_action: target_action&.name,
            target_url: target_action&.name ? ct_path(target_action&.name, @model) : ""
          }
          options = build_field_attributes(form_obj, cm_field, classes, additional_attributes, data_attributes, add_placeholder: false)

          concat form_obj.check_box(cm_field.field_name, options)
          concat content_tag(:label, cm_field.label, class: "cm-checkbox-label", for: checkbox_id)
        end
      end

      def cm_checkbox_group_field(form_obj, cm_field, value, additional_class, _target_action, _options_url)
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

      def cm_radio_button_field(form_obj, cm_field, value, _additional_class, _target_action, _options_url)
        radio_button_options = select_collection_value(form_obj.object, cm_field)
        content_tag :div do
          radio_button_options.each do |option_key, option_value|
            concat format_radio_option(option_value || option_key, option_key, cm_field, form_obj, value)
          end
        end
      end

      def cm_radio_button_group_field(form_obj, cm_field, value, _additional_class, _target_action, _options_url)
        radio_button_options = select_collection_value(form_obj.object, cm_field)
        content_tag :div, class: "btn-group", role: "group" do
          radio_button_options.each do |option_key, option_value|
            format_radio_button_group_option(option_value || option_key, option_key, cm_field, form_obj, value)
          end
        end
      end

      def cm_hidden_field(form_obj, cm_field, value, _additional_class, _target_action, _options_url)
        additional_attributes = {
          name: cm_field.html_attrs[:name] || "#{form_obj.object_name}[#{cm_field.field_name}]"
        }
        options = build_field_attributes(form_obj, cm_field, "", additional_attributes, {}, value:, add_placeholder: false)

        form_obj.hidden_field cm_field.field_name, options
      end

      def cm_email_field(form_obj, cm_field, value, required_class, _target_action, _options_url)
        classes = "field-control #{required_class}"
        options = build_field_attributes(form_obj, cm_field, classes, {}, {}, value:)

        form_obj.email_field cm_field.field_name, options
      end

      ### HELPER METHOD ###

      # Validation errors on associations land on the association name
      # (e.g. :user for `belongs_to :user`), while the field uses the
      # foreign key (:user_id) — so both spellings are checked.
      def field_error_attributes(field_name)
        name = field_name.to_s
        attributes = [name.to_sym]
        attributes << name.sub(/_id$/, "").to_sym if name.end_with?("_id")
        attributes << name.sub(/_ids$/, "").pluralize.to_sym if name.end_with?("_ids")
        attributes
      end

      def field_error_messages(object, field_name)
        field_error_attributes(field_name).flat_map { |attribute| object.errors[attribute] }
      end

      def build_field_data_attributes(cm_field, extra_attributes = {})
        {
          cm_id: cm_field.field_name,
          cm_required: cm_field.is_required
        }.merge(extra_attributes)
      end

      def build_field_attributes(form_obj, cm_field, classes, additional_attributes = {}, data_attributes = {}, value: :__cm_none__,
        add_placeholder: true)
        options = {
          class: classes,
          disabled: cm_field.disabled.call(form_obj.object)
        }

        options[:placeholder] = cm_field.placeholder if add_placeholder

        options[:value] = value unless value == :__cm_none__

        options = options.merge(additional_attributes)
        options[:data] = build_field_data_attributes(cm_field, data_attributes)
        merge_wrapper_options(options, cm_field.html_attrs)
      end

      def field_value_generator(form_obj, cm_field)
        if params.dig(*extract_symbols(form_obj.object_name).prepend(:cm_pf).append(cm_field.field_name)).present?
          params.dig(*extract_symbols(form_obj.object_name).prepend(:cm_pf).append(cm_field.field_name))
        elsif cm_field.default_value.present?
          resolve_field_value(form_obj, cm_field, :default_value)
        elsif cm_field.input_type.to_s.include?("custom")
          nil
        else
          form_obj.object.send(cm_field.field_name)
        end
      end

      # Extracts symbols from the input string.
      # Converts the draft_order[draft_order_product_attributes][property_ids][] string to
      # [:draft_order_product_attributes] removes th draft_order by dropping it
      # At line 324 it is prepended with :cm_pf, [:cm_pf, :draft_order_product_attributes]
      # and appended with the field name, e.g., [:cm_pf, :draft_order_product_attributes, :property_ids].
      def extract_symbols(input)
        input.scan(/\w+/).map(&:to_sym).drop(1) # Drop the first symbol which is usually the model name
      end

      def resolve_field_value(form_obj, cm_field, attribute)
        resolve_field_attribute(form_obj.object, cm_field, attribute)
      end

      def attachment_list(form_obj, cm_field, _value, _additional_class, _target_action, data_attributes: {})
        attached = form_obj.object.send(cm_field.field_name)
        attachment_name = "#{form_obj.object_name}_#{cm_field.field_name}_attachments"
        return if defined?(::Paperclip) && attached.instance_of?(::Paperclip::Attachment)

        destroy_ids = progressive_attachment_destroy_ids
        content_tag(:div, data: {section: "image-preview"}.merge(data_attributes)) do
          if attached.instance_of?(ActiveStorage::Attached::Many)
            attached.each do |attachment|
              next if destroy_ids.include?(attachment.id.to_s)

              concat attachment_with_icon(cm_field, attachment, attachment_name:)
            end
          elsif attached&.attached? && !destroy_ids.include?(attached.id.to_s)
            concat attachment_with_icon(cm_field, attached, attachment_name:)
          end
        end
      end

      def attachment_with_icon(cm_field, attachment, attachment_name:)
        content_tag(:div, data: {section: "destroy-attachment", ar_id: attachment.id, attachment_name:}) do
          show_thumbnail = cm_field.image_preview || %i[single_file_upload multi_file_upload].include?(cm_field.input_type)
          if show_thumbnail
            attachment_url = attachment.respond_to?(:url) ? attachment.url : url_for(attachment)
            attachment_content_type = if attachment.respond_to?(:blob) && attachment.blob
              attachment.blob.content_type
            elsif attachment.respond_to?(:content_type)
              attachment.content_type
            end

            thumbnail_src = attachment_content_type&.include?("image") ? attachment_url : CmAdmin::PREVIEW_NOT_AVAILABLE_IMAGE_PATH
            concat(content_tag(:a, href: attachment_url, target: "_blank") do
              image_tag(thumbnail_src, height: 50, width: 50, class: "rounded")
            end)
          end

          truncated_name = attachment.filename.to_s
          truncated_name = "#{truncated_name[0..7]}...#{truncated_name[-7..]}" if truncated_name.length > 15
          concat(content_tag(:div, class: "cm-upload-file-info") do
            concat content_tag(:span, truncated_name, class: "btn-link")
            if attachment.respond_to?(:blob) && attachment.blob
              concat content_tag(:span, number_to_human_size(attachment.blob.byte_size), class: "cm-upload-file-size")
            end
          end)
          if cm_field.input_type == :single_file_upload
            concat(content_tag(:button, "", class: "btn-ghost", type: "button", data: {action: "click->single-file-upload#removeAttachment"}) do
              concat tag.i(class: "fa-regular fa-xmark")
            end)
          elsif cm_field.input_type == :multi_file_upload
            concat(content_tag(:button, "", class: "btn-ghost", type: "button", data: {action: "click->multi-file-upload#removeAttachment"}) do
              concat tag.i(class: "fa-regular fa-xmark")
            end)
          end
        end
      end

      # Refactor: Collection argument can be removed.
      # helper_method argument will accept a method where value can be passed.
      def select_collection_value(object, cm_field, value = nil)
        if cm_field.fetch_config
          fetch_selected_options(object, cm_field, value)
        elsif cm_field.helper_method
          send(cm_field.helper_method, object, cm_field.field_name)
        elsif cm_field.collection
          cm_field.collection
        elsif object.class.defined_enums[cm_field.field_name.to_s]
          object.class.send(cm_field.field_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
        else
          []
        end
      end

      def fetch_selected_options(object, cm_field, value)
        return [] if value.blank?

        config = cm_field.fetch_config
        model = config[:model].constantize
        unless model.column_names.include?(config[:value])
          return cm_field.collection.presence || [] if cm_field.helper_method.blank?

          options = send(cm_field.helper_method, object, cm_field.field_name)
          return options
        end

        model.where(config[:value] => value).map do |record|
          [record.public_send(config[:title]), record.public_send(config[:value])]
        end
      end

      def select_fetch_data_attributes(form_obj, cm_field)
        config = cm_field.fetch_config
        return {} unless config

        payload = config.merge(object_class: form_obj.object.class.name, object_id: form_obj.object.id)
        config_hash = Rails.application.message_verifier(:cm_admin_fetch_config).generate(payload)

        {
          select_fetch_url_value: cm_admin.fetch_options_path(config: config_hash),
          select_dependent_fields_value: config[:dependent_fields].index_with { |field| form_obj.field_name(field) }
        }
      end

      def format_check_box(val, key, form_obj, cm_field, additional_class, is_checked)
        content_tag :div, class: "cm-check" do
          checkbox_id = "#{@model.name.underscore}_#{cm_field.field_name}_#{val}"
          concat check_box_tag "#{@model.name.underscore}[#{cm_field.field_name}][]", val, is_checked,
            merge_wrapper_options(
              {
                class: "check #{additional_class}",
                id: checkbox_id,
                disabled: cm_field.disabled.call(form_obj.object),
                data: {cm_id: cm_field.field_name, cm_required: cm_field.is_required}
              }, cm_field.html_attrs
            )
          concat content_tag(:label, key, class: "cm-checkbox-label", for: checkbox_id)
        end
      end

      def format_radio_option(option_value, key, cm_field, form_obj, current_value)
        content_tag :div, class: "cm-check" do
          radio_id = "#{form_obj.object_name}_#{cm_field.field_name}_#{option_value}"
          concat form_obj.radio_button cm_field.field_name, option_value,
            merge_wrapper_options(
              {
                id: radio_id,
                class: "radio",
                data: {cm_id: cm_field.field_name, cm_required: cm_field.is_required},
                checked: current_value == option_value
              }, cm_field.html_attrs
            )
          concat content_tag(:label, key, for: radio_id)
        end
      end

      def format_radio_button_group_option(option_value, key, cm_field, form_obj, current_value)
        id = "#{cm_field.field_name}_#{option_value}"
        radio = form_obj.radio_button cm_field.field_name, option_value,
          merge_wrapper_options(
            {
              id:,
              data: {cm_id: cm_field.field_name, cm_required: cm_field.is_required},
              checked: current_value == option_value
            }, cm_field.html_attrs
          )
        # Bootstrap 6 toggle buttons put `.btn-check` on the label, with the input nested inside it.
        label_class = cm_field.header_html_attrs[:class].presence || "btn-outline theme-inverse btn-sm"
        label_attrs = merge_wrapper_options({class: "btn-check #{label_class}"}, cm_field.header_html_attrs.except(:class))
        concat(content_tag(:label, label_attrs) do
          concat radio
          concat key
        end)
      end

      def merge_wrapper_options(options, html_attrs)
        if html_attrs
          options.merge(html_attrs) do |key, oldval, newval|
            case key.to_s
            when "class"
              "#{oldval} #{newval}"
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

      private

      def safe_parse_datetime(value)
        DateTime.parse(value)
      rescue ArgumentError
        nil
      end

      def format_date_value(value, format, timezone: nil)
        parsed = value.instance_of?(String) ? safe_parse_datetime(value) : value
        parsed = parsed.in_time_zone(timezone) if parsed.present? && timezone.present?
        parsed&.strftime(format) || (value if value.instance_of?(String))
      end

      def call_display_if(display_if_proc, record, params)
        if display_if_proc.parameters.length >= 2 && display_if_proc.parameters[1][0] != :rest
          display_if_proc.call(record, params)
        else
          display_if_proc.call(record)
        end
      end

      def build_lexxy_prompt
        templates = CmAdmin::Authorization.policy_scope(@model.ar_model.name, :rich_text_templates, ::CmPrompt)
        template_items = templates.map { |t| build_lexxy_item(t) }.join
        <<~HTML.html_safe
          <lexxy-prompt trigger="/" name="template" insert-editable-text>#{template_items}</lexxy-prompt>
        HTML
      rescue
        "".html_safe
      end

      def build_lexxy_item(template)
        label = ERB::Util.html_escape(template.slug)
        value = template.prompt
        <<~HTML
          <lexxy-prompt-item search="#{label}" data-template-id="#{template.id}" data-template-slug="#{template.slug}">
            <template type="menu">#{label}</template>
            <template type="editor">#{value}</template>
          </lexxy-prompt-item>
        HTML
      end
    end
  end
end
