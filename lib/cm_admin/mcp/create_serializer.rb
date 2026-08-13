# frozen_string_literal: true

module CmAdmin
  module Mcp
    module CreateSerializer
      module_function

      def serialize(model, ar_object)
        base_data = {
          'id' => nil,
          'new_record' => true
        }

        base_data.merge(
          form_fields: form_fields_for(model, ar_object),
          sections: sections_for(model, ar_object)
        )
      end

      def form_fields_for(model, ar_object)
        Array(model.available_fields[:new]).filter_map do |entity|
          next unless entity.is_a?(::CmAdmin::Models::Section)

          serialize_section(entity, ar_object)
        end
      end

      def sections_for(model, ar_object)
        Array(model.available_fields[:new]).filter_map do |entity|
          next unless entity.is_a?(::CmAdmin::Models::Section)

          {
            name: entity.section_name.to_s,
            display_name: entity.section_name.to_s.humanize,
            fields: serialize_section_fields(entity, ar_object)
          }
        end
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
        field_name = form_field.field_name.to_s
        value = get_field_value_for_mcp(ar_object, form_field)

        field_data = {
          name: field_name,
          label: form_field.label.to_s,
          input_type: form_field.input_type.to_s,
          value: serialize_field_value(value, form_field),
          required: is_field_required_for_mcp?(ar_object, form_field),
          placeholder: form_field.placeholder&.to_s,
          helper_text: form_field.helper_text&.to_s
        }

        # Add options for select fields using existing CM Admin infrastructure
        field_data[:options] = get_field_options_using_helper(form_field, ar_object) if %i[single_select multi_select].include?(form_field.input_type)

        # Add validation rules using existing CM Admin validation detection
        field_data[:validations] = get_field_validations_for_mcp(ar_object, form_field)

        field_data
      end

      def serialize_field_value(value, form_field)
        case form_field.input_type
        when :boolean
          !!value
        when :date, :datetime
          value&.iso8601
        when :multi_select
          Array(value)
        else
          value
        end
      end

      def get_field_value_for_mcp(ar_object, form_field)
        # For create forms, use default values or nil
        return unless form_field.default_value.present?

        fetch_default_value_for_mcp(ar_object, form_field)
      end

      def is_field_required_for_mcp?(ar_object, form_field)
        associated_field = ar_object.class.reflect_on_all_associations(:belongs_to).reject do |a|
          a.options[:optional] || "#{a.name}_id" != form_field.field_name.to_s
        end
        ar_object._validators[form_field.field_name].map(&:kind).include?(:presence) ||
          associated_field.present? ||
          form_field.is_required
      rescue StandardError
        form_field.is_required
      end

      def get_field_options_using_helper(form_field, ar_object)
        # Use existing CM Admin options logic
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

      def get_field_validations_for_mcp(ar_object, form_field)
        validations = []
        validations << { type: 'required', message: 'cannot be blank' } if is_field_required_for_mcp?(ar_object, form_field)
        validations
      end


      def fetch_default_value_for_mcp(ar_object, form_field)
        # Use existing CM Admin default value logic
        if form_field.default_value.is_a?(Symbol)
          # For simplicity, return the default value directly for MCP
          form_field.default_value.to_s
        elsif form_field.default_value.is_a?(Proc)
          form_field.default_value.call(ar_object)
        else
          form_field.default_value
        end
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
