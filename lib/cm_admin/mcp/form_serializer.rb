# frozen_string_literal: true

module CmAdmin
  module Mcp
    module FormSerializer
      module_function

      def serialize(model, ar_object, action:)
        base_data = if action == :edit
                      data = ar_object.as_json
                      if ar_object.respond_to?(:friendly_id) || ar_object.respond_to?(:formatted_id)
                        data['friendly_id'] = ar_object.try(:friendly_id) || ar_object.try(:formatted_id)
                      end
                      if ar_object.class.respond_to?(:rich_text_association_names)
                        ar_object.class.rich_text_association_names.each do |association_name|
                          field_name = association_name.to_s.sub(/^rich_text_/, '')
                          data[field_name] = ar_object.send(field_name)&.body&.to_s if ar_object.respond_to?(field_name)
                        end
                      end
                      data
                    else
                      { 'id' => nil, 'new_record' => true }
                    end

        fields = Array(model.available_fields[action]).filter_map do |entity|
          next unless entity.is_a?(::CmAdmin::Models::Section)

          serialize_section(entity, ar_object)
        end

        base_data.merge(
          sections: fields
        )
      end

      def serialize_section(section, ar_object)
        return unless section_visible?(section, ar_object)

        {
          name: section.section_name.to_s,
          display_name: section.section_name.to_s.humanize,
          fields: serialize_section_fields(section, ar_object)
        }
      end

      def resolve_dynamic_fields(section, ar_object)
        return unless section.dynamic_fields.present?

        section.section_fields = []
        section.instance_exec(ar_object, nil, &section.dynamic_fields)
      end

      def serialize_section_fields(section, ar_object)
        resolve_dynamic_fields(section, ar_object)
        section.section_fields.filter_map do |item|
          case item[:type]
          when :form_field, :field
            field = item[:object]
            next unless field.is_a?(::CmAdmin::Models::FormField)
            next unless field.display_if.call(ar_object)

            serialize_form_field(field, ar_object)
          when :nested_section
            nested_section = item[:object]
            next unless section_visible?(nested_section, ar_object)

            serialize_section_fields(nested_section, ar_object)
          end
        end
      end

      def serialize_form_field(form_field, ar_object)
        field_data = {
          name: form_field.field_name.to_s,
          label: form_field.label.to_s,
          input_type: form_field.input_type.to_s,
          value: serialize_field_value(get_field_value(ar_object, form_field), form_field),
          required: field_required?(ar_object, form_field),
          placeholder: form_field.placeholder&.to_s,
          helper_text: form_field.helper_text&.to_s,
          validations: field_validations(ar_object, form_field)
        }
        field_data[:options] = field_options(form_field, ar_object) if %i[single_select multi_select].include?(form_field.input_type)
        field_data
      end

      def serialize_field_value(value, form_field)
        case form_field.input_type
        when :boolean then !!value
        when :date, :datetime then value&.iso8601
        when :multi_select then Array(value)
        else value
        end
      end

      def get_field_value(ar_object, form_field)
        if ar_object.respond_to?(form_field.field_name)
          ar_object.send(form_field.field_name)
        elsif form_field.default_value.present?
          fetch_default_value(ar_object, form_field)
        end
      end

      def fetch_default_value(ar_object, form_field)
        if form_field.default_value.is_a?(Proc)
          form_field.default_value.call(ar_object)
        elsif form_field.default_value.is_a?(Symbol)
          form_field.default_value.to_s
        else
          form_field.default_value
        end
      end

      def field_required?(ar_object, form_field)
        associated_field = ar_object.class.reflect_on_all_associations(:belongs_to).reject do |a|
          a.options[:optional] || "#{a.name}_id" != form_field.field_name.to_s
        end
        ar_object._validators[form_field.field_name].map(&:kind).include?(:presence) ||
          associated_field.present? ||
          form_field.is_required
      rescue StandardError
        form_field.is_required
      end

      def field_validations(ar_object, form_field)
        field_required?(ar_object, form_field) ? [{ type: 'required', message: 'cannot be blank' }] : []
      end

      def field_options(form_field, ar_object)
        if form_field.helper_method
          helper = build_helper_context
          ar_object ? helper.send(form_field.helper_method, ar_object) : helper.send(form_field.helper_method)
        elsif form_field.collection.present?
          form_field.collection.to_a
        else
          []
        end
      rescue StandardError => e
        Rails.logger.error "[mcp] failed to get options for #{form_field.field_name}: #{e.message}"
        []
      end

      def section_visible?(section, ar_object)
        section.display_if.respond_to?(:call) ? section.display_if.call(ar_object) : true
      end

      def build_helper_context
        helper = Object.new.extend(::CmAdmin::CustomHelper)
        helper.define_singleton_method(:params) { ActionController::Parameters.new }
        helper
      end
    end
  end
end
