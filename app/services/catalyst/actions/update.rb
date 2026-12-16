module Catalyst
  module Actions
    class Update < Base
      def call
        set_audit_context(action_name: "update")
        ar_object = fetch_ar_object(scoped_records_source, params[:id])
        error = inline_field_error(ar_object)
        return inline_field_failure(error) if error

        ar_object.assign_attributes(update_params)
        prepare_resource(ar_object)
        save_resource
      end

      private

      def update_params
        return resource_params if params[:inline_field].blank?

        resource_params.slice(inline_edit_field.field_name.to_s)
      end

      # Inline edits PATCH a single field through this action. The field must be
      # flagged `inline_edit` on the declaring model's views, appear on the
      # record's edit form, and be writable — otherwise the update is rejected.
      def inline_field_error(ar_object)
        return if params[:inline_field].blank?

        field = inline_edit_field
        return "#{params[:inline_field]} is not editable inline" if field.blank? || !model.edit_form_field?(params[:inline_field], ar_object)
        unless ar_object.respond_to?(:"#{field.field_name}=") && resource_params.key?(field.field_name.to_s)
          return "#{field.field_name} cannot be updated"
        end

        nil
      end

      # The `inline_edit` flag lives on the declaring model's views, which can
      # differ from the record's model when the column is declared on a parent
      # model's tab action — the Stimulus controller sends it as `inline_model`.
      def inline_edit_field
        return if params[:inline_field].blank?

        @inline_edit_field ||= begin
          declaring_model = Catalyst::Model.find_by(name: params[:inline_model].to_s) || model
          declaring_model&.inline_editable_field(params[:inline_field])
        end
      end

      def inline_field_failure(error)
        respond(
          html: {redirect_to: request.referrer || ct_path(:index, model), alert: error},
          json: {json: {message: error}, status: :unprocessable_entity}
        )
      end

      # The Stimulus controller swaps the cell's content for the re-rendered
      # display value returned here after a successful inline edit.
      def save_success_json(message:, reload_url:)
        json = super
        field = inline_edit_field
        json[:display] = inline_edit_display(field) if field
        json
      end

      def inline_edit_display(field)
        helpers = controller.helpers
        value = ERB::Util.html_escape(helpers.show_field_value(ar_object, field))
        value.presence || helpers.tag.span("—", class: "inline-edit__empty")
      end
    end
  end
end
