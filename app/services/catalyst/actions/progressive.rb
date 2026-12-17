module Catalyst
  module Actions
    # Handles all requests for progressive (multi-step) new/edit forms — the
    # initial render as well as the step-by-step wizard submissions — so the
    # standard New/Edit/Create/Update actions stay untouched.
    class Progressive < Base
      def call
        return progressive_form_render if controller.action_name.in?(%w[new edit])

        set_audit_context(action_name: controller.action_name)
        progressive_form_submit
      end

      private

      def progressive_form_render
        ar_object = if current_action.name == "new"
          prepare_resource(ar_model.new)
        else
          prepare_resource(fetch_ar_object(reachable_records, params[:id], action_name: controller.action_name))
        end
        Catalyst::Authorization.ensure_offered!(current_action, ar_object) if current_action.name == "edit"
        prepare_progressive_form
        ar_object.assign_attributes(progressive_form_state)
        progressive_draft&.restore_attachments(ar_object)
        render_page { {html: {render: progressive_form_view}} }
      end

      def progressive_form_submit
        prepare_resource(progressive_ar_object)

        if params[:target_step].present?
          save_progressive_step_index([params[:target_step].to_i, 0].max)
          return progressive_step_result
        end

        step_index = params[:step].to_i
        if params[:wizard_action_back].present?
          save_progressive_step_index([step_index - 1, 0].max)
          return progressive_step_result
        end

        unless step_valid?(step_index)
          flash.now[:alert] = "Please correct the errors before continuing"
          return progressive_step_result(status: :unprocessable_entity)
        end

        return advance_to_next_step(step_index) unless last_progressive_step?(step_index)

        progressive_save_resource
      end

      def progressive_ar_object
        if current_action.name == "new"
          progressive_form_params(params)
        else
          record = fetch_ar_object(reachable_records, params[:id], action_name: controller.action_name)
          Catalyst::Authorization.ensure_offered!(current_action, record)
          record.assign_attributes(progressive_form_attributes(params))
          progressive_draft&.restore_attachments(record)
          record
        end
      end

      def save_progressive_step_index(step_index)
        with_progressive_draft { |draft| draft.step_index = step_index }
      end

      def last_progressive_step?(step_index)
        step_index >= current_action.steps.length - 1
      end

      def advance_to_next_step(step_index)
        save_progressive_step_index(step_index + 1)
        progressive_step_result
      end

      def progressive_step_result(status: :ok)
        respond(
          html: {render: progressive_form_view, status:},
          turbo_stream: -> { progressive_step_stream_options(status) }
        )
      end

      def progressive_step_stream_options(status)
        {
          stream: {
            action: :update_all,
            target: "body",
            html: controller.render_to_string(progressive_form_view, formats: [:html])
          },
          status:
        }
      end

      def step_valid?(step_index)
        ar_object.valid?
        step = current_action.steps[step_index]
        return false unless step

        attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step.field_for_error?(attr) }
        attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
        ar_object.errors.empty?
      end
    end
  end
end
