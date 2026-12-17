module Catalyst
  module Actions
    module Helpers
      module Record
        def fetch_ar_object(model_object, id)
          Catalyst::Authorization.find_record(model_object, id)
        end

        def fetch_record_from_show_scope
          fetch_ar_object(Catalyst::Authorization.policy_scope(model.name, :show), params[:id])
        end

        def scoped_records_source(action_name: controller.action_name)
          Catalyst::Authorization.policy_scope(model.name, action_name, ar_model)
        end

        def resource_params(form_params = params)
          columns = model.ar_model.columns_hash.map do |_key, ar_adapter|
            ar_adapter.sql_type_metadata.sql_type.ends_with?("[]") ? {ar_adapter.name => []} : ar_adapter.name.to_sym
          end
          columns += model.ar_model.stored_attributes.values.flatten
          permittable_fields = model.additional_permitted_fields + columns.reject { |i| Catalyst::REJECTABLE_FIELDS.include?(i) }
          permittable_fields += attachment_fields(model.ar_model.name.constantize)
          nested_table_fields = get_nested_table_fields(model.available_fields[:new])
          nested_table_fields += get_nested_table_fields(model.available_fields[:edit])
          nested_table_fields += get_nested_table_fields(current_action.steps.flat_map(&:entities)) if current_action&.progressive?
          nested_fields = nested_table_fields.uniq.map do |nested_table_field|
            generate_nested_params(nested_table_field)
          end
          permittable_fields += nested_fields
          model.ar_model.columns.map { |col| permittable_fields << col.name.split("_cents") if col.name.include?("_cents") }
          form_params.require(model.ar_model.model_name.param_key.to_sym).permit(*permittable_fields)
            .except(*server_attributes.keys)
        end

        # Attributes the model sets itself when a record is created here, whatever the request sends.
        def server_attributes
          model.ar_model.try(:ct_server_attributes) || {}
        end

        def get_nested_table_fields(fields)
          nested_table_fields = []
          fields.each do |field|
            if field.instance_of?(Catalyst::Models::Row)
              nested_table_fields += field.sections.map(&:nested_table_fields).flatten
            elsif field.instance_of?(Catalyst::Models::Section)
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
          association_name = reflection&.name

          column_names = reflection&.klass&.column_names || []
          column_names = column_names.map { |column_name| column_name.gsub("_cents", "") }
          column_names = column_names.reject { |column_name| Catalyst::REJECTABLE_FIELDS.include?(column_name) }.map(&:to_sym) + %i[id _destroy]

          nested_table_field.associated_fields&.each do |associated_field|
            column_names << generate_nested_params(associated_field)
          end
          column_names += attachment_fields(reflection.klass) if reflection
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
          assign_instance_variable(:@current_action, Catalyst::Models::Action.find_by(model, name: action_name.to_s))
          return unless current_action

          scoped_model = fetch_records_for_show_or_associated_action
          assign_instance_variable(:@ar_object, fetch_ar_object(scoped_model, action_params[:id]))
          return unless current_action.child_records

          assign_instance_variable(:@reflection, model.ar_model.reflect_on_association(current_action.child_records))
          reflection = controller.instance_variable_get(:@reflection)
          associated_model = if reflection.klass.column_names.include?("type")
            Catalyst::Model.find_by(name: reflection.plural_name.classify)
          else
            Catalyst::Model.find_by(name: reflection.klass.name)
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
            Catalyst::Models::Action.find_by(associated_model, name: "index")&.eager_load_associations.presence
          child_records = child_records.lazy_preload(*eager_load_associations) if eager_load_associations.present?
          child_records = Catalyst::Authorization.policy_scope(model.name, action_name, child_records)
          child_records = apply_scopes(child_records)

          associated_index_action = Catalyst::Models::Action.find_by(associated_model, name: "index")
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

          scoped = Catalyst::Authorization.policy_scope(model.name, action_name, record.class)
          unless scoped.exists?(id: record.id)
            assign_instance_variable(:@has_one_permission_denied, true)
            return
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
          Catalyst::Authorization.authorize!(model.name, ar_object, controller.action_name)
        end

        def build_singular_nested_associations
          nested_fields = get_nested_table_fields(model.available_fields[:new]) + get_nested_table_fields(model.available_fields[:edit])
          nested_fields.map(&:field_name).uniq.each do |association_name|
            reflection = model.ar_model.reflect_on_association(association_name)
            ar_object.public_send(:"build_#{association_name}") if reflection && !reflection.collection?
          end
        end

        def authorize_with_policy(resource = nil)
          Catalyst::Authorization.authorize!(model.name, resource || model.ar_model, current_action&.name || controller.action_name)
        end

        private

        def save_resource
          return respond(**save_failure_formats) unless Catalyst::Authorization.save_within_scope(ar_object, scoped_records_source)

          redirect_url = append_ct_bc_to_redirect_url(save_redirect_url)
          ActiveStorage::Attachment.where(id: params["attachment_destroy_ids"], record: attachment_destruction_records).destroy_all if params["attachment_destroy_ids"].present?
          message = save_success_message
          reload_url = append_ct_bc_to_redirect_url(ct_path(:edit, model, ar_object)) if params["commit_action"] == "save_and_continue"
          respond(
            html: {redirect_to: redirect_url, allow_other_host: true, flash: {success: message}, **created_notice_banner},
            json: {json: {message:, data: {id: ar_object&.id, name: record_name}, reload_url:}, status: :ok},
            **drawer_saved_format(message)
          )
        rescue => e
          respond(
            html: {redirect_to: request.referrer || ct_path(:index, model), alert: e.message},
            json: {json: {message: e.message}, status: :unprocessable_entity},
            **drawer_errors_format([e.message])
          )
        end

        def save_failure_formats
          {
            # Turbo only renders a form response that redirects or fails, so a 200 would leave the errors unseen.
            html: {render: "/catalyst/main/new", status: :unprocessable_entity, alert: "#{ctrl_action&.formatted_name} #{model&.formatted_name} was unsuccessful"},
            json: {json: {message: ar_object.errors.full_messages.join(",")}, status: :unprocessable_entity},
            **drawer_errors_format(ar_object.errors.full_messages)
          }
        end

        def drawer_submission?
          params[:ct_drawer].present?
        end

        def drawer_saved_format(message)
          return {} unless drawer_submission?

          add_another = params["commit_action"] == "submit_and_add_another"
          saved = {id: ar_object&.id, name: record_name}
          notice = created_notice
          {turbo_stream: -> {
            if add_another
              assign_instance_variable(:@ar_object, model.ar_model.new)
              set_parent_association_from_drawer
            end
            {render: "catalyst/main/drawer_saved", locals: {message:, saved:, add_another:, source: params[:ct_drawer], notice:}}
          }}
        end

        def created_notice
          ar_object.try(:ct_created_notice)
        end

        def created_notice_banner
          notice = created_notice
          notice ? {banners: {custom_action_success: notice}} : {}
        end

        def drawer_errors_format(messages)
          return {} unless drawer_submission?

          {turbo_stream: {stream: {action: :replace, target: "ct-drawer-errors", partial: "layouts/drawer_form_errors", locals: {messages:}},
                          status: :unprocessable_entity}}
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

        def append_ct_bc_to_redirect_url(redirect_url)
          return redirect_url if redirect_url.blank? || params[:ct_bc].blank?

          append_ct_bc_to_url(redirect_url, normalize_ct_bc(params[:ct_bc]))
        end
      end
    end
  end
end
