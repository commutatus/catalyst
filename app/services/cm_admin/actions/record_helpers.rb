module CmAdmin
  module Actions
    module RecordHelpers
      def fetch_ar_object(model_object, id)
        return model_object.friendly.find(id) if model_object.respond_to?(:friendly)

        return model_object.find_by!(formatted_id: id) if id.to_s.match?(/\A[A-Z]+-\d+\z/) && model_object.column_names.include?("formatted_id")

        model_object.find(id)
      end

      def scoped_records_source(scope_class = nil)
        scope_class ||= "CmAdmin::#{model.name}Policy#{controller.action_name.classify}Scope".safe_constantize
        scope_class ? scope_class.new(Current.user, model.name.constantize).resolve : ar_model
      end

      def ensure_within_permission_scope(ar_object, scope_class = nil)
        scope = scoped_records_source(scope_class)
        return if scope.equal?(ar_model) || !scope.respond_to?(:scope_for_create)

        constraints = scope.scope_for_create.stringify_keys
        if constraints.empty?
          raise Pundit::NotAuthorizedError, "not authorized to perform this action on a record outside your permission scope" unless scope.where_clause.empty?

          return
        end

        constraints.each do |attribute, expected|
          record_value = ar_object[attribute]
          next if record_value.nil? && ar_object.new_record?
          next if record_value == ar_object.class.type_for_attribute(attribute).cast(expected)

          raise Pundit::NotAuthorizedError, "not authorized to perform this action on a record outside your permission scope"
        end
      end

      def resource_params(form_params = params)
        columns = model.ar_model.columns_hash.map do |_key, ar_adapter|
          ar_adapter.sql_type_metadata.sql_type.ends_with?("[]") ? {ar_adapter.name => []} : ar_adapter.name.to_sym
        end
        columns += model.ar_model.stored_attributes.values.flatten
        permittable_fields = model.additional_permitted_fields + columns.reject { |i| CmAdmin::REJECTABLE_FIELDS.include?(i) }
        permittable_fields += attachment_fields(model.ar_model.name.constantize)
        nested_table_fields = get_nested_table_fields(model.available_fields[:new])
        nested_table_fields += get_nested_table_fields(model.available_fields[:edit])
        nested_fields = nested_table_fields.uniq.map do |nested_table_field|
          generate_nested_params(nested_table_field)
        end
        permittable_fields += nested_fields
        model.ar_model.columns.map { |col| permittable_fields << col.name.split("_cents") if col.name.include?("_cents") }
        form_params.require(model.name.underscore.to_sym).permit(*permittable_fields)
      end

      def get_nested_table_fields(fields)
        nested_table_fields = []
        fields.each do |field|
          if field.instance_of?(CmAdmin::Models::Row)
            nested_table_fields += field.sections.map(&:nested_table_fields).flatten
          elsif field.instance_of?(CmAdmin::Models::Section)
            nested_table_fields += field.nested_table_fields.flatten
          end
        end
        nested_table_fields.flatten
      end

      def generate_nested_params(nested_table_field)
        nested_ar_model = if nested_table_field.parent_field
          nested_table_field.parent_field.to_s.classify.constantize
        else
          model.ar_model
        end
        reflection = nested_ar_model.reflect_on_association(nested_table_field.field_name.to_sym)
        table_name = reflection&.class_name&.constantize&.table_name
        association_name = reflection&.name

        column_names = table_name.to_s.classify.constantize.column_names
        column_names = column_names.map { |column_name| column_name.gsub("_cents", "") }
        column_names = column_names.reject { |column_name| CmAdmin::REJECTABLE_FIELDS.include?(column_name) }.map(&:to_sym) + %i[id _destroy]

        nested_table_field.associated_fields&.each do |associated_field|
          column_names << generate_nested_params(associated_field)
        end
        column_names += attachment_fields(table_name.to_s.classify.constantize)
        model.additional_permitted_fields.each do |permitted_field|
          next unless permitted_field.is_a?(Hash)

          process_nested_field_attributes(permitted_field, nested_table_field, column_names)
        end
        {"#{association_name}_attributes" => column_names}
      end

      def attachment_fields(model_object)
        model_object.reflect_on_all_associations.map do |reflection|
          next if reflection.options[:polymorphic]

          if reflection.class.name.include?("HasOne")
            reflection.name.to_s.gsub("_attachment", "").gsub("rich_text_", "").to_sym
          elsif reflection.class.name.include?("HasMany")
            {reflection.name.to_s.gsub("_attachments", "") => []}
          end
        end.compact
      end

      def process_nested_field_attributes(permitted_field, nested_table_field, column_names)
        nested_field_key = "#{nested_table_field.field_name}_attributes"

        return unless permitted_field.with_indifferent_access.key?(nested_field_key)

        attrs = permitted_field.with_indifferent_access[nested_field_key]
        process_attribute_array(attrs, column_names) if attrs.is_a?(Array)
      end

      def process_attribute_array(attrs, column_names)
        attrs.each do |attr_item|
          case attr_item
          when Hash
            attr_item.with_indifferent_access.each do |key, value|
              column_names << {key => []} if value.is_a?(Array)
            end
          when Symbol
            column_names << attr_item
          end
        end
      end

      def prepare_resource(ar_object)
        assign_ivar(:@ar_object, ar_object)
        resource_identifier
        ar_object
      end

      def resource_identifier
        if ar_object.blank? && params[:id].present?
          record, associated, associated_record = load_custom_action_records(controller.action_name, params)
          assign_ivar(:@ar_object, record)
          assign_ivar(:@associated_model, associated)
          assign_ivar(:@associated_ar_object, associated_record)
          return if controller.performed?
        end
        if defined? "CmAdmin::#{controller.controller_name.classify}Policy".constantize
          controller.send(:authorize, ar_object,
            policy_class: "CmAdmin::#{controller.controller_name.classify}Policy".constantize)
        end
        aar_model = request.url.split("/")[-2].classify.constantize if params[:aar_id]
        assign_ivar(:@associated_ar_object, fetch_ar_object(aar_model, params[:aar_id])) if params[:aar_id]
        nested_fields = get_nested_table_fields(model.available_fields[:new])
        nested_fields += get_nested_table_fields(model.available_fields[:edit])
        reflections = model.ar_model.reflect_on_all_associations
        assign_ivar(:@reflections, reflections)
        nested_fields.each do |nested_field|
          table_name = nested_field.field_name
          reflection = reflections.find { |x| x if x.name == table_name }
          ar_object.send(:"build_#{table_name}") if controller.action_name == "new" && reflection.macro != :has_many
        end
      end

      def authorize_with_policy(resource = nil)
        policy_class_name = "CmAdmin::#{controller.controller_name.classify}Policy"
        policy_class = policy_class_name.safe_constantize
        return unless policy_class

        query = current_action&.name&.then { |name| :"#{name}?" }
        controller.send(:authorize, resource || model.ar_model, query, policy_class:)
      end
    end
  end
end
