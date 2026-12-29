module Catalyst
  module Actions
    module Helpers
      module Record
        def fetch_ar_object(model_object, id)
          Catalyst::Authorization.find_record(model_object, id)
        end

        def fetch_record_from_show_scope
          Catalyst::Authorization.authorize!(model.name, model.ar_model, :show)
          fetch_ar_object(reachable_records(:show), params[:id])
        end

        def reachable_records(action_name = controller.action_name)
          Catalyst::Authorization.authorize!(model.name, ar_model, action_name)
          Catalyst::Authorization.records_for(model.name, action_name)
        end

        def scoped_records_source(action_name: controller.action_name)
          Catalyst::Authorization.authorize!(model.name, ar_model, action_name)
          Catalyst::Authorization.policy_scope(model.name, action_name, ar_model)
        end

        def resource_params(form_params = params)
          raw = form_params.require(model.ar_model.model_name.param_key.to_sym).except(*server_attributes.keys)
          parent_link = Catalyst::ParentLink.new(model, form_params)
          parent_keys = (form_action_name == :new) ? parent_link.permitted_keys(raw) : []
          Catalyst::FormParams.new(
            raw:,
            record: form_probe_record,
            definition: Catalyst::FormDefinition.new(model.ar_model, form_entities, include_partials: true),
            params: form_params,
            additional: model.additional_permitted_fields + parent_keys,
            associated_record: parent_link.record,
            name: "#{model.name} #{form_action_name}"
          ).permit
        end

        # Attributes the model sets itself when a record is created here, whatever the form declares or the request sends.
        def server_attributes
          model.ar_model.try(:ct_server_attributes) || {}
        end

        def form_action_name = (current_action&.name == "edit") ? :edit : :new

        # A form that declares no fields renders an input for every column (see FormHelper#form_with_all_fields).
        def form_entities
          entities = Catalyst::FormDefinition.entities_for(model, form_action_name)
          return entities if entities.present?

          names = model.ar_model.column_names - Catalyst::REJECTABLE_FIELDS
          names += model.ar_model.stored_attributes.values.flatten.map(&:to_s)
          names.map do |name|
            Catalyst::Models::FormField.new(name.to_sym, nil, ar_model: model.ar_model)
          end
        end

        # The form's fields depend on the record as it was when the form was shown, so this is loaded separately from
        # the record being saved.
        def form_probe_record
          record = (form_action_name == :new) ? model.ar_model.new : fetch_ar_object(scoped_records_source, params[:id])
          state = progressive_form_state.reject do |name, _value|
            name.end_with?("_ids", "_attributes") || !record.respond_to?(:"#{name}=")
          end
          record.assign_attributes(state)
          record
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

          Catalyst::Authorization.authorize!(model.name, model.ar_model, action_name)
          scoped_model = reachable_records(show_or_associated_action_name)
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
            html: {redirect_to: redirect_url, allow_other_host: current_action.redirect_to.present?, flash: {success: message}, **created_notice_banner},
            json: {json: save_success_json(message:, reload_url:), status: :ok},
            **drawer_saved_format(message)
          )
        rescue => e
          message = save_error_message(e)
          respond(
            html: {redirect_to: request.referrer || ct_path(:index, model), alert: message},
            json: {json: {message:}, status: :unprocessable_entity},
            **drawer_errors_format([message])
          )
        end

        def save_error_message(error)
          return error.message if error.is_a?(Catalyst::NotAuthorizedError) || error.is_a?(ActiveRecord::RecordInvalid)

          # Logged as well because Rails.error does nothing when the host app has no error subscriber.
          Rails.logger.error("[catalyst] Saving #{model.name} failed: #{error.class}: #{error.message}")
          Catalyst.report_error(error, model: model.name, action: current_action&.name, record_id: ar_object&.id)
          "Something went wrong while saving. Please try again."
        end

        def save_success_json(message:, reload_url:)
          {message:, data: {id: ar_object&.id, name: record_name}, reload_url:}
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
          else
            back_to_form = %w[submit_and_add_another save_and_continue].include?(params["commit_action"])
            safe_return_path(back_to_form ? request.referrer : params["referrer"]) || ct_record_path(model, ar_object)
          end
        end

        def save_success_message
          if current_action&.name == "new" && params["commit_action"] == "submit_and_add_another" && ct_path?(:show, model)
            show_path = ct_path(:show, model, ar_object)
            helpers.safe_join(["#{model&.formatted_name} was created. ", helpers.link_to("View now.", show_path, class: "toast-link", target: "_blank")])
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
