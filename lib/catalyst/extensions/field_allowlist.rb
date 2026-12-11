module Catalyst
  module Extensions
    # The fields an extension may write: the ones on the model's edit form, so a stored form or value never reaches a
    # column the user's edit screen does not already offer (no ct_role_id unless editing it is already allowed), minus
    # names matched by filter_parameters (passwords, tokens) and inputs whose params cannot be permitted safely.
    module FieldAllowlist
      UNSUPPORTED_INPUT_TYPES = %i[single_file_upload multi_file_upload hidden].freeze
      ARRAY_INPUT_TYPES = %i[multi_select checkbox_group].freeze

      module_function

      # field name => the edit form's FormField, reused so labels, options and helper methods stay identical.
      def form_fields(ct_model)
        collect(ct_model.defined_fields[:edit]).each_with_object({}) do |form_field, fields|
          name = form_field.field_name.to_s
          next if fields.key?(name) || unsupported?(form_field) || sensitive?(name)

          fields[name] = form_field
        end
      end

      def permit_list(form_fields)
        form_fields.map { |field| array_input?(field) ? {field.field_name.to_s => []} : field.field_name.to_sym }
      end

      def array_input?(form_field) = ARRAY_INPUT_TYPES.include?(form_field.input_type.to_sym)

      # Columns that may be read to decide whether an action shows, or grouped and summed on a dashboard.
      def readable_columns(ar_model)
        ar_model.column_names.reject { |name| sensitive?(name) }
      end

      def sensitive?(name)
        parameter_filter.filter(name.to_s => "visible")[name.to_s] != "visible"
      end

      def parameter_filter
        ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
      end

      def unsupported?(form_field)
        UNSUPPORTED_INPUT_TYPES.include?(form_field.input_type.to_sym)
      end

      def collect(entities)
        Array(entities).flat_map do |entity|
          case entity
          when Catalyst::Models::FormField then [entity]
          when Catalyst::Models::Row then collect(entity.row_fields) + collect(entity.sections)
          when Catalyst::Models::Section then collect(entity.section_fields.map { |item| item[:object] }) + collect(entity.rows)
          else []
          end
        end
      end
    end
  end
end
