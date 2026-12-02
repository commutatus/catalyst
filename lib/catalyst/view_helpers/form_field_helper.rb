module Catalyst
  module ViewHelpers
    module FormFieldHelper
      def input_field_for_column(form_obj, ct_field, is_required: nil)
        return unless call_display_if(ct_field.display_if, form_obj.object, params)

        value = field_value_generator(form_obj, ct_field)
        is_required = ct_field.required_for?(form_obj.object.class) if is_required.nil?
        is_invalid = field_error_messages(form_obj.object, ct_field.field_name).present?
        additional_class = is_required ? "required" : ""
        additional_class += " is-invalid" if is_invalid
        send(:"ct_#{ct_field.input_type}_field", form_obj, ct_field, value, additional_class)
      end

      def ct_integer_field(form_obj, ct_field, value, additional_class)
        classes = "field-control #{additional_class}"
        data_attributes = {behaviour: "integer-only"}
        options = build_field_attributes(form_obj, ct_field, classes, {}, data_attributes, value:)

        form_obj.text_field ct_field.field_name, options
      end

      def ct_decimal_field(form_obj, ct_field, value, additional_class)
        classes = "field-control #{additional_class}"
        data_attributes = {behaviour: "decimal-only"}
        options = build_field_attributes(form_obj, ct_field, classes, {}, data_attributes, value:)

        form_obj.text_field ct_field.field_name, options
      end

      def ct_string_field(form_obj, ct_field, value, additional_class)
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, ct_field, classes, {}, {}, value:)

        form_obj.text_field ct_field.field_name, options
      end

      def ct_color_picker_field(form_obj, ct_field, value, additional_class)
        classes = "field-control form-control-color #{additional_class}"
        additional_attributes = {type: "color"}
        options = build_field_attributes(form_obj, ct_field, classes, additional_attributes, {}, value:)

        form_obj.text_field ct_field.field_name, options
      end

      def ct_phone_field(form_obj, ct_field, value, required_class)
        classes = "field-control #{required_class}"
        options = build_field_attributes(form_obj, ct_field, classes, {}, {}, value:)
        form_obj.telephone_field ct_field.field_name, options
      end

      #  For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def ct_switch_field(form_obj, ct_field, value, additional_class)
        content_tag :div, class: "ct-check" do
          switch_id = "#{form_obj.object_name}_#{ct_field.field_name}"
          classes = additional_class.to_s
          additional_attributes = {
            id: switch_id,
            role: "switch",
            switch: true,
            checked: value == true || %w[1 t true on].include?(value.to_s.downcase.strip)
          }
          options = build_field_attributes(form_obj, ct_field, classes, additional_attributes, {}, add_placeholder: false)

          concat content_tag(:div, form_obj.check_box(ct_field.field_name, options), class: "switch")
          concat content_tag(:label, ct_field.label, class: "ct-switch-label", for: switch_id)
        end
      end

      def ct_custom_string_field(form_obj, ct_field, value, additional_class)
        field_name = ct_field.html_attrs[:name] || ct_field.field_name
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, ct_field, classes, {}, {}, value:)

        text_field_tag field_name, value, options
      end

      def ct_single_select_field(form_obj, ct_field, value, additional_class)
        data_attributes = {
          ct_helper_method: ct_field.helper_method&.to_s,
          controller: "select",
          **select_fetch_data_attributes(form_obj, ct_field)
        }
        attrs = build_field_attributes(form_obj, ct_field, additional_class, {id: form_obj.field_id(ct_field.field_name)},
          data_attributes, add_placeholder: false)

        render Catalyst::UI::Select::Component.new(name: form_obj.field_name(ct_field.field_name),
          options: select_collection_value(form_obj.object, ct_field, value), value:, placeholder: ct_field.placeholder, **attrs)
      end

      def ct_custom_single_select_field(form_obj, ct_field, value, additional_class)
        field_name = ct_field.html_attrs[:name] || ct_field.field_name
        data_attributes = {
          ct_helper_method: ct_field.helper_method&.to_s,
          controller: "select"
        }
        attrs = build_field_attributes(form_obj, ct_field, additional_class, {id: sanitize_to_id(field_name)},
          data_attributes, add_placeholder: false)

        render Catalyst::UI::Select::Component.new(name: field_name,
          options: select_collection_value(form_obj.object, ct_field), value:, placeholder: ct_field.placeholder, **attrs)
      end

      def ct_multi_select_field(form_obj, ct_field, value, additional_class)
        data_attributes = {
          ct_helper_method: ct_field.helper_method&.to_s,
          controller: "select",
          **select_fetch_data_attributes(form_obj, ct_field)
        }
        attrs = build_field_attributes(form_obj, ct_field, additional_class, {id: form_obj.field_id(ct_field.field_name)},
          data_attributes, add_placeholder: false)

        render Catalyst::UI::Select::Component.new(name: form_obj.field_name(ct_field.field_name, multiple: true),
          options: select_collection_value(form_obj.object, ct_field, value), value:, placeholder: ct_field.placeholder,
          multiple: true, **attrs)
      end

      def ct_date_field(form_obj, ct_field, value, additional_class)
        datepicker_field(form_obj, ct_field, additional_class, mode: :date,
          value: format_date_value(value, "%Y-%m-%d"))
      end

      def ct_custom_date_field(form_obj, ct_field, value, additional_class)
        datepicker_field(form_obj, ct_field, additional_class, mode: :date,
          value: format_date_value(value, "%Y-%m-%d"),
          name: ct_field.html_attrs[:name] || ct_field.field_name)
      end

      def ct_datetime_field(form_obj, ct_field, value, additional_class)
        timezone = resolve_field_value(form_obj, ct_field, :timezone).presence
        data = timezone ? {timezone:} : {}
        value = timezone ? format_date_value(value, "%Y-%m-%dT%H:%M:00Z", timezone: "UTC") : format_date_value(value, "%Y-%m-%dT%H:%M")

        datepicker_field(form_obj, ct_field, additional_class, mode: :datetime, value:, data:)
      end

      def datepicker_field(form_obj, ct_field, additional_class, mode:, value:, data: {}, name: nil)
        options = build_field_attributes(form_obj, ct_field, "field-control #{additional_class}",
          {id: "#{form_obj.object_name}_#{ct_field.field_name}", autocomplete: "off"}, data, value:)
        name = options.delete(:name) || name || "#{form_obj.object_name}[#{ct_field.field_name}]"

        render Catalyst::UI::Datepicker::Component.new(mode:, name:, value:, visible_input_attrs: options)
      end

      def ct_text_field(form_obj, ct_field, value, additional_class)
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, ct_field, classes, {}, {}, value:)

        form_obj.text_area ct_field.field_name, options
      end

      def ct_rich_text_field(form_obj, ct_field, value, additional_class)
        classes = "field-control #{additional_class}"
        options = build_field_attributes(form_obj, ct_field, classes, {}, {}, value:)
        form_obj.rich_text_area(ct_field.field_name, options) { build_lexxy_prompt }
      end

      def ct_single_file_upload_field(form_obj, ct_field, value, additional_class)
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
          input_data_attrs = ct_field.html_attrs || {}
          options = build_field_attributes(form_obj, ct_field, classes, {}, input_data_attrs, add_placeholder: false)

          concat attachment_list(form_obj, ct_field, value, additional_class,
            data_attributes: {"single-file-upload-target": "preview"})
          attached_obj = form_obj.object.send(ct_field.field_name)
          is_attached = attached_obj&.attached? && !progressive_attachment_destroy_ids.include?(attached_obj.id.to_s)
          is_disabled = ct_field.disabled.call(form_obj.object)
          concat(
            label_tag(
              ct_field.field_name,
              class: "ct-file-upload-label #{additional_class} #{"hidden" if is_attached} #{"disabled" if is_disabled}",
              for: form_obj.field_id(ct_field.field_name),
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
          concat form_obj.file_field(ct_field.field_name, options)
        end
      end

      def ct_multi_file_upload_field(form_obj, ct_field, value, additional_class)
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
          input_data_attrs = ct_field.html_attrs || {}
          options = build_field_attributes(form_obj, ct_field, classes, additional_attributes, input_data_attrs, add_placeholder: false)

          concat attachment_list(form_obj, ct_field, value, additional_class,
            data_attributes: {"multi-file-upload-target": "preview"})
          concat(
            label_tag(
              ct_field.field_name,
              class: "ct-file-upload-label #{additional_class} #{"disabled" if ct_field.disabled.call(form_obj.object)}",
              for: form_obj.field_id(ct_field.field_name),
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
          concat form_obj.file_field(ct_field.field_name, options)
        end
      end

      # For understanding difference between switch and check_box, refer to https://blog.uxtweak.com/checkbox-vs-toggle-switch/
      def ct_check_box_field(form_obj, ct_field, value, additional_class)
        content_tag :div, class: "ct-check" do
          checkbox_id = "#{form_obj.object_name}_#{ct_field.field_name}"
          classes = "check #{additional_class}"

          additional_attributes = {
            id: checkbox_id,
            checked: value.presence
          }

          options = build_field_attributes(form_obj, ct_field, classes, additional_attributes, {}, add_placeholder: false)

          concat form_obj.check_box(ct_field.field_name, options)
          concat content_tag(:label, ct_field.label, class: "ct-checkbox-label", for: checkbox_id)
        end
      end

      def ct_checkbox_group_field(form_obj, ct_field, value, additional_class)
        checkbox_options = select_collection_value(form_obj.object, ct_field)
        content_tag :div do
          concat form_obj.text_field ct_field.field_name, name: "#{@model.ar_model.model_name.param_key}[#{ct_field.field_name}][]",
            value: nil, hidden: true
          checkbox_options.each do |option_key, option_value|
            is_checked = value.include?(option_value)
            concat format_check_box(option_value || option_key, option_key, form_obj, ct_field, additional_class, is_checked)
          end
        end
      end

      def ct_radio_button_field(form_obj, ct_field, value, _additional_class)
        radio_button_options = select_collection_value(form_obj.object, ct_field)
        content_tag :div do
          radio_button_options.each do |option_key, option_value|
            concat format_radio_option(option_value || option_key, option_key, ct_field, form_obj, value)
          end
        end
      end

      def ct_radio_button_group_field(form_obj, ct_field, value, _additional_class)
        radio_button_options = select_collection_value(form_obj.object, ct_field)
        content_tag :div, class: "btn-group", role: "group" do
          radio_button_options.each do |option_key, option_value|
            format_radio_button_group_option(option_value || option_key, option_key, ct_field, form_obj, value)
          end
        end
      end

      # The records table as an input. A fetch_config resolves its scope; otherwise the
      # collection (or helper_method) returns the records themselves. The columns come
      # from the field's block, or default to the index columns of the records' catalyst
      # model.
      def ct_table_select_field(form_obj, ct_field, value, additional_class)
        object = form_obj.object
        config = fetch_config_for_field(ct_field, object)
        records = config ? [] : select_collection_value(object, ct_field)
        options = {
          input_name: form_obj.field_name(ct_field.field_name),
          value_method: ct_field.resolved_value_method(records, object),
          disabled: ct_field.disabled.call(object),
          input_html: merge_wrapper_options(
            {class: additional_class, data: {ct_id: ct_field.field_name, ct_required: ct_field.is_required}}, ct_field.html_attrs
          )
        }
        remote = config ? table_select_remote_attrs(config, form_obj, ct_field.table_columns, options) : {}
        render Catalyst::UI::TableSelect::Component.new(columns: ct_field.columns_for(records, object), records:,
          viewer: ::Current.user, selected: value, **options, **remote)
      end

      def ct_hidden_field(form_obj, ct_field, value, _additional_class)
        additional_attributes = {
          name: ct_field.html_attrs[:name] || "#{form_obj.object_name}[#{ct_field.field_name}]"
        }
        options = build_field_attributes(form_obj, ct_field, "", additional_attributes, {}, value:, add_placeholder: false)

        form_obj.hidden_field ct_field.field_name, options
      end

      def ct_email_field(form_obj, ct_field, value, required_class)
        classes = "field-control #{required_class}"
        options = build_field_attributes(form_obj, ct_field, classes, {}, {}, value:)

        form_obj.email_field ct_field.field_name, options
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

      def build_field_data_attributes(ct_field, extra_attributes = {})
        {
          ct_id: ct_field.field_name,
          ct_required: ct_field.is_required
        }.merge(extra_attributes)
      end

      def build_field_attributes(form_obj, ct_field, classes, additional_attributes = {}, data_attributes = {}, value: :__ct_none__,
        add_placeholder: true)
        options = {
          class: classes,
          disabled: ct_field.disabled.call(form_obj.object)
        }

        options[:placeholder] = ct_field.placeholder if add_placeholder

        options[:value] = value unless value == :__ct_none__

        options = options.merge(additional_attributes)
        options[:data] = build_field_data_attributes(ct_field, data_attributes)
        merge_wrapper_options(options, ct_field.html_attrs)
      end

      def field_value_generator(form_obj, ct_field)
        if params.dig(*extract_symbols(form_obj.object_name).prepend(:ct_pf).append(ct_field.field_name)).present?
          params.dig(*extract_symbols(form_obj.object_name).prepend(:ct_pf).append(ct_field.field_name))
        elsif ct_field.default_value.present?
          resolve_field_value(form_obj, ct_field, :default_value)
        elsif ct_field.input_type.to_s.include?("custom")
          nil
        else
          form_obj.object.send(ct_field.field_name)
        end
      end

      # Extracts symbols from the input string.
      # Converts the draft_order[draft_order_product_attributes][property_ids][] string to
      # [:draft_order_product_attributes] removes th draft_order by dropping it
      # At line 324 it is prepended with :ct_pf, [:ct_pf, :draft_order_product_attributes]
      # and appended with the field name, e.g., [:ct_pf, :draft_order_product_attributes, :property_ids].
      def extract_symbols(input)
        input.scan(/\w+/).map(&:to_sym).drop(1) # Drop the first symbol which is usually the model name
      end

      def resolve_field_value(form_obj, ct_field, attribute)
        resolve_field_attribute(form_obj.object, ct_field, attribute)
      end

      def attachment_list(form_obj, ct_field, _value, _additional_class, data_attributes: {})
        attached = form_obj.object.send(ct_field.field_name)
        attachment_name = "#{form_obj.object_name}_#{ct_field.field_name}_attachments"
        return if defined?(::Paperclip) && attached.instance_of?(::Paperclip::Attachment)

        destroy_ids = progressive_attachment_destroy_ids
        content_tag(:div, data: {section: "image-preview"}.merge(data_attributes)) do
          if attached.instance_of?(ActiveStorage::Attached::Many)
            attached.each do |attachment|
              next if destroy_ids.include?(attachment.id.to_s)

              concat attachment_with_icon(ct_field, attachment, attachment_name:)
            end
          elsif attached&.attached? && !destroy_ids.include?(attached.id.to_s)
            concat attachment_with_icon(ct_field, attached, attachment_name:)
          end
        end
      end

      def attachment_with_icon(ct_field, attachment, attachment_name:)
        content_tag(:div, data: {section: "destroy-attachment", ar_id: attachment.id, attachment_name:}) do
          show_thumbnail = ct_field.image_preview || %i[single_file_upload multi_file_upload].include?(ct_field.input_type)
          if show_thumbnail
            attachment_url = attachment.respond_to?(:url) ? attachment.url : url_for(attachment)
            attachment_content_type = if attachment.respond_to?(:blob) && attachment.blob
              attachment.blob.content_type
            elsif attachment.respond_to?(:content_type)
              attachment.content_type
            end

            thumbnail_src = attachment_content_type&.include?("image") ? attachment_url : Catalyst::PREVIEW_NOT_AVAILABLE_IMAGE_PATH
            concat(content_tag(:a, href: attachment_url, target: "_blank") do
              image_tag(thumbnail_src, height: 50, width: 50, class: "rounded")
            end)
          end

          truncated_name = attachment.filename.to_s
          truncated_name = "#{truncated_name[0..7]}...#{truncated_name[-7..]}" if truncated_name.length > 15
          concat(content_tag(:div, class: "ct-upload-file-info") do
            concat content_tag(:span, truncated_name, class: "btn-link")
            if attachment.respond_to?(:blob) && attachment.blob
              concat content_tag(:span, number_to_human_size(attachment.blob.byte_size), class: "ct-upload-file-size")
            end
          end)
          if ct_field.input_type == :single_file_upload
            concat(content_tag(:button, "", class: "btn-ghost", type: "button", data: {action: "click->single-file-upload#removeAttachment"}) do
              concat tag.i(class: "fa-regular fa-xmark")
            end)
          elsif ct_field.input_type == :multi_file_upload
            concat(content_tag(:button, "", class: "btn-ghost", type: "button", data: {action: "click->multi-file-upload#removeAttachment"}) do
              concat tag.i(class: "fa-regular fa-xmark")
            end)
          end
        end
      end

      # A table_select with a fetch_config loads its rows from a signed URL that
      # carries the columns and row-input options, so the endpoint renders the same
      # table; dependent fields map to their input names for reloading on change.
      # Without a block the endpoint uses the config model's index columns itself.
      def table_select_remote_attrs(config, form_obj, block_columns, options)
        columns = block_columns.map { |column| Catalyst::TableColumn.wrap(column) }
          .select { |column| column.visible_to?(::Current.user) }
          .map(&:to_h)
        signed = config.with_object(form_obj.object).for_table(columns:, **options)
        {
          fetch_url: catalyst.fetch_options_path(config: signed.signed_payload),
          dependent_fields: config.dependent_fields.index_with { |field| dependent_field_name(form_obj, field) }
        }
      end

      # Refactor: Collection argument can be removed.
      # helper_method argument will accept a method where value can be passed.
      def select_collection_value(object, ct_field, value = nil)
        fetch_config = fetch_config_for_field(ct_field, object)
        if fetch_config
          fetch_selected_options(object, ct_field, value, fetch_config)
        elsif ct_field.helper_method
          send(ct_field.helper_method, object, ct_field.field_name)
        elsif ct_field.collection
          ct_field.collection
        elsif object.class.defined_enums[ct_field.field_name.to_s]
          object.class.send(ct_field.field_name.to_s.pluralize).keys.map { |key| [key.titleize, key] }
        else
          []
        end
      end

      def fetch_selected_options(object, ct_field, value, fetch_config)
        pairs = fetch_config.selected_option_pairs(value)
        return pairs if pairs

        return ct_field.collection.presence || [] if ct_field.helper_method.blank?

        send(ct_field.helper_method, object, ct_field.field_name)
      end

      def select_fetch_data_attributes(form_obj, ct_field)
        fetch_config = fetch_config_for_field(ct_field, form_obj.object)
        config = fetch_config&.with_object(form_obj.object)
        return {} unless config

        {
          select_fetch_url_value: catalyst.fetch_options_path(config: config.signed_payload),
          select_dependent_fields_value: config.dependent_fields.index_with { |field| dependent_field_name(form_obj, field) }
        }
      end

      def dependent_field_name(form_obj, field)
        *parents, name = field.split(".")
        builder = parents.reduce(form_obj) { |current, _| current.options[:parent_builder] || current }
        builder.field_name(name)
      end

      def format_check_box(val, key, form_obj, ct_field, additional_class, is_checked)
        content_tag :div, class: "ct-check" do
          checkbox_id = "#{@model.ar_model.model_name.param_key}_#{ct_field.field_name}_#{val}"
          concat check_box_tag "#{@model.ar_model.model_name.param_key}[#{ct_field.field_name}][]", val, is_checked,
            merge_wrapper_options(
              {
                class: "check #{additional_class}",
                id: checkbox_id,
                disabled: ct_field.disabled.call(form_obj.object),
                data: {ct_id: ct_field.field_name, ct_required: ct_field.is_required}
              }, ct_field.html_attrs
            )
          concat content_tag(:label, key, class: "ct-checkbox-label", for: checkbox_id)
        end
      end

      def format_radio_option(option_value, key, ct_field, form_obj, current_value)
        content_tag :div, class: "ct-check" do
          radio_id = "#{form_obj.object_name}_#{ct_field.field_name}_#{option_value}"
          concat form_obj.radio_button ct_field.field_name, option_value,
            merge_wrapper_options(
              {
                id: radio_id,
                class: "radio",
                data: {ct_id: ct_field.field_name, ct_required: ct_field.is_required},
                checked: current_value == option_value
              }, ct_field.html_attrs
            )
          concat content_tag(:label, key, for: radio_id)
        end
      end

      def format_radio_button_group_option(option_value, key, ct_field, form_obj, current_value)
        id = "#{ct_field.field_name}_#{option_value}"
        radio = form_obj.radio_button ct_field.field_name, option_value,
          merge_wrapper_options(
            {
              id:,
              data: {ct_id: ct_field.field_name, ct_required: ct_field.is_required},
              checked: current_value == option_value
            }, ct_field.html_attrs
          )
        # Bootstrap 6 toggle buttons put `.btn-check` on the label, with the input nested inside it.
        label_class = ct_field.header_html_attrs[:class].presence || "btn-outline theme-inverse btn-sm"
        label_attrs = merge_wrapper_options({class: "btn-check #{label_class}"}, ct_field.header_html_attrs.except(:class))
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

      def fetch_config_for_field(ct_field, object)
        ct_field.fetch_config(object)
      end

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
        templates = Catalyst::Authorization.policy_scope(@model.ar_model.name, :rich_text_templates, ::Catalyst::Prompt)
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
