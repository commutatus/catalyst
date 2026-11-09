module CmAdmin
  module Actions
    module Helpers
      module Record
        def fetch_ar_object(model_object, id)
          ScopedRecordLookup.fetch_ar_object(model_object, id)
        end

        def fetch_record_from_show_scope
          show_scope = "CmAdmin::#{model.name}PolicyShowScope".constantize.new(Current.user, model.name.constantize).resolve
          fetch_ar_object(show_scope, params[:id])
        end

        def scoped_records_source(scope_class = nil, action_name: controller.action_name)
          ScopedRecordLookup.records_source(ar_model, model.name, action_name, scope_class)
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
          nested_table_fields += get_nested_table_fields(current_action.steps.flat_map(&:entities)) if current_action&.progressive?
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
          assign_instance_variable(:@ar_object, ar_object)
          load_and_authorize_resource
          ar_object
        end

        def load_and_authorize_resource
          if ar_object.blank? && params[:id].present?
            load_custom_action_records(controller.action_name, params)
            return if pending_redirect
          end
          authorize_resource
          build_singular_nested_associations if controller.action_name == "new"
        end

        def load_custom_action_records(action_name, action_params)
          assign_instance_variable(:@current_action, CmAdmin::Models::Action.find_by(model, name: action_name.to_s))
          return unless current_action

          scoped_model = fetch_records_for_show_or_associated_action
          assign_instance_variable(:@ar_object, fetch_ar_object(scoped_model, action_params[:id]))
          return unless current_action.child_records

          assign_instance_variable(:@reflection, model.ar_model.reflect_on_association(current_action.child_records))
          reflection = controller.instance_variable_get(:@reflection)
          associated_model = if reflection.klass.column_names.include?("type")
            CmAdmin::Model.find_by(name: reflection.plural_name.classify)
          else
            CmAdmin::Model.find_by(name: reflection.klass.name)
          end
          assign_instance_variable(:@associated_model, associated_model)

          child_records = ar_object.send(current_action.child_records)

          set_current_ct_page_view

          if current_action.has_one?
            return assign_instance_variable(:@associated_ar_object, load_has_one_record(child_records, action_name))
          end

          default_view_url = default_ct_page_view_url
          if default_view_url.present?
            @pending_redirect = default_view_url
            return
          end

          eager_load_associations = current_action.eager_load_associations.presence ||
            CmAdmin::Models::Action.find_by(associated_model, name: "index")&.eager_load_associations.presence
          child_records = child_records.lazy_preload(*eager_load_associations) if eager_load_associations.present?
          child_records = "CmAdmin::#{model.name}Policy#{action_name.classify}Scope".constantize
            .new(Current.user, child_records)
            .resolve
          child_records = apply_scopes(child_records)

          associated_index_action = CmAdmin::Models::Action.find_by(associated_model, name: "index")
          filter_action = associated_index_action || current_action
          assign_instance_variable(:@filters, filter_action.filters)
          assign_instance_variable(:@applied_filter_params, associated_model.filter_params(action_params, action: filter_action))
          associated_ar_object = if child_records.is_a? ActiveRecord::Relation
            filter_by(action_params, child_records, parent_record: ar_object,
              filter_params: applied_filter_params)
          else
            child_records
          end
          assign_instance_variable(:@associated_ar_object, associated_ar_object)
        end

        def load_has_one_record(child_records, action_name)
          record = child_records.is_a?(ActiveRecord::Relation) ? child_records.first : child_records
          return unless record

          policy_scope_class = "CmAdmin::#{model.name}Policy#{action_name.classify}Scope".safe_constantize
          if policy_scope_class
            scoped = policy_scope_class.new(Current.user, record.class).resolve
            unless scoped.exists?(id: record.id)
              assign_instance_variable(:@has_one_permission_denied, true)
              return
            end
          end

          scopes = (Array(model.default_scopes) + Array(current_action.scopes)).compact.uniq
          if scopes.present? && record.class.respond_to?(scopes.first)
            scoped_records = record.class.where(id: record.id)
            scopes.each { |scope| scoped_records = scoped_records.send(scope) }
            unless scoped_records.exists?
              assign_instance_variable(:@has_one_permission_denied, true)
              return
            end
          end

          record
        end

        def authorize_resource
          policy_class = "CmAdmin::#{controller.controller_name.classify}Policy".safe_constantize
          controller.send(:authorize, ar_object, policy_class:) if policy_class
        end

        def build_singular_nested_associations
          nested_fields = get_nested_table_fields(model.available_fields[:new]) + get_nested_table_fields(model.available_fields[:edit])
          nested_fields.map(&:field_name).uniq.each do |association_name|
            reflection = model.ar_model.reflect_on_association(association_name)
            ar_object.public_send(:"build_#{association_name}") if reflection && !reflection.collection?
          end
        end

        def authorize_with_policy(resource = nil)
          policy_class_name = "CmAdmin::#{controller.controller_name.classify}Policy"
          policy_class = policy_class_name.safe_constantize
          return unless policy_class

          query = current_action&.name&.then { |name| :"#{name}?" }
          controller.send(:authorize, resource || model.ar_model, query, policy_class:)
        end

        private

        def save_resource
          return respond(**save_failure_formats) unless ar_object.save

          redirect_url = append_cm_bc_to_redirect_url(save_redirect_url)
          ActiveStorage::Attachment.where(id: params["attachment_destroy_ids"], record: attachment_destruction_records).destroy_all if params["attachment_destroy_ids"].present?
          message = save_success_message
          reload_url = append_cm_bc_to_redirect_url(ct_path(:edit, model, ar_object)) if params["commit_action"] == "save_and_continue"
          respond(
            html: {redirect_to: redirect_url, allow_other_host: true, flash: {success: message}},
            json: {json: {message:, data: {id: ar_object&.id, name: record_name}, reload_url:}, status: :ok}
          )
        rescue => e
          respond(
            html: {redirect_to: request.referrer || ct_path(:index, model), alert: e.message},
            json: {json: {message: e.message}, status: :unprocessable_entity}
          )
        end

        def save_failure_formats
          {
            html: {render: "/cm_admin/main/new", alert: "#{ctrl_action&.formatted_name} #{model&.formatted_name} was unsuccessful"},
            json: {json: {message: ar_object.errors.full_messages.join(",")}, status: :unprocessable_entity}
          }
        end

        def save_redirect_url
          if current_action.redirect_to.present?
            current_action.redirect_to.call(ar_object)
          elsif %w[submit_and_add_another save_and_continue].include?(params["commit_action"])
            request.referrer
          elsif params["referrer"]
            params["referrer"]
          else
            ct_path(:show, model, ar_object)
          end
        end

        def save_success_message
          if current_action&.name == "new" && params["commit_action"] == "submit_and_add_another"
            show_path = ct_path(:show, model, ar_object)
            "#{model&.formatted_name} was created. <a class='toast-link' href='#{show_path}' target='_blank'>View now.</a>".html_safe
          elsif current_action&.name == "new"
            "#{model&.formatted_name} was created."
          elsif current_action&.name == "edit"
            "#{model&.formatted_name} was updated"
          else
            "#{ctrl_action&.formatted_name} #{model&.formatted_name} was successful"
          end
        end

        def record_name
          if ar_object.respond_to?(:formatted_name)
            ar_object.formatted_name
          elsif ar_object.respond_to?(:name)
            ar_object.name
          else
            ar_object&.id
          end
        end

        def attachment_destruction_records
          fields = get_nested_table_fields(model.available_fields[:new])
          fields += get_nested_table_fields(model.available_fields[:edit])
          fields += get_nested_table_fields(current_action.steps.flat_map(&:entities)) if current_action&.progressive?
          fields.map(&:field_name).uniq.each_with_object([ar_object]) do |assoc_name, records|
            records.concat(Array(ar_object.public_send(assoc_name))) if ar_object.persisted? && ar_object.respond_to?(assoc_name)
          end
        end

        def append_cm_bc_to_redirect_url(redirect_url)
          return redirect_url if redirect_url.blank? || params[:cm_bc].blank?

          append_cm_bc_to_url(redirect_url, normalize_cm_bc(params[:cm_bc]))
        end
      end
    end
  end
end
