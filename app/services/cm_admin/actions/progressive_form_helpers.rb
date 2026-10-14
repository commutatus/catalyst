module CmAdmin
  module Actions
    module ProgressiveFormHelpers
      def progressive_form?
        current_action&.progressive?
      end

      def progressive_form_state
        return {} unless model && current_action

        state = session[progressive_form_key]
        state ? state.except('saved_at') : {}
      end

      def progressive_form_attributes(form_params)
        attributes = if form_params.key?(model.name.underscore)
                       resource_params(form_params).to_h.reject { |_key, value| file_value?(value) }
                     else
                       {}
                     end
        state = progressive_form_state.merge(attributes).stringify_keys
        session[progressive_form_key] = state.merge('saved_at' => Time.current.to_i)
        state
      end

      # Uploaded files cannot survive the session draft round trip (the session
      # store serializes them into plain hashes), so they are excluded from the
      # draft state instead of crashing ActiveStorage on the next step.
      def file_value?(value)
        return true if value.is_a?(ActionDispatch::Http::UploadedFile)

        value.is_a?(Array) && value.any? { |item| item.is_a?(ActionDispatch::Http::UploadedFile) }
      end

      def progressive_form_params(form_params)
        record = model.ar_model.name.classify.constantize.new(progressive_form_state)
        record.assign_attributes(progressive_form_attributes(form_params))
        assign_ivar(:@ar_object, record)
      end

      def progressive_form_responder(form_params)
        resource_identifier
        return if controller.performed?

        step_index = form_params[:step].to_i
        if form_params[:wizard_action_back].present?
          save_progressive_step_index([step_index - 1, 0].max)
          return controller.redirect_to(progressive_form_path)
        end

        unless step_valid?(step_index)
          store_progressive_errors
          flash.now[:alert] = 'Please correct the errors before continuing'
          controller.render(progressive_form_view, status: :unprocessable_entity)
          return
        end

        return advance_to_next_step(step_index) unless last_progressive_step?(step_index)

        resource_responder
        clear_progressive_state if ar_object.errors.empty?
      end

      def save_progressive_step_index(step_index)
        session[progressive_step_key] = step_index
      end

      def saved_progressive_step_index
        session[progressive_step_key]&.to_i
      end

      def progressive_form_view
        current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
      end

      def clear_progressive_state
        session.delete(progressive_form_key)
        session.delete(progressive_step_key)
        session.delete(progressive_form_errors_key)
      end

      def progressive_form_errors_key
        :"#{progressive_session_prefix}_errors"
      end

      def store_progressive_errors
        session[progressive_form_errors_key] = ar_object.errors.messages
      end

      def restore_progressive_errors(record)
        stored = session.delete(progressive_form_errors_key)
        return record unless stored.is_a?(Hash)

        step_index = saved_progressive_step_index || 0
        remaining = {}
        stored.each do |attribute, messages|
          owner = current_action.steps.index { |step| step.field_for_error?(attribute) }
          if owner.nil? || owner == step_index
            Array(messages).each { |message| record.errors.add(attribute, message) }
          else
            remaining[attribute] = messages
          end
        end
        session[progressive_form_errors_key] = remaining if remaining.present?
        record
      end

      def prepare_progressive_form
        return unless progressive_form?

        clear_progressive_state if saved_progressive_step_index.blank?
      end

      def last_progressive_step?(step_index)
        step_index >= current_action.steps.length - 1
      end

      def advance_to_next_step(step_index)
        store_progressive_errors
        save_progressive_step_index(step_index + 1)
        controller.redirect_to(progressive_form_path)
      end

      def step_valid?(step_index)
        ar_object.valid?
        step = current_action.steps[step_index]
        attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step.field_for_error?(attr) }
        attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
        ar_object.errors.empty?
      end

      def progressive_form_path
        if current_action.name == 'new'
          cm_admin.send("cm_new_#{model.name.underscore}_path")
        else
          cm_admin.send("cm_edit_#{model.name.underscore}_path", params[:id])
        end
      end

      def progressive_session_prefix
        "#{CmAdmin::ProgressiveFormHelper::SESSION_KEY_PREFIX}_#{model.name.underscore}_#{current_action.name}_#{params[:id] || 'new'}"
      end

      def progressive_form_key
        :"#{progressive_session_prefix}"
      end

      def progressive_step_key
        :"#{progressive_session_prefix}_step"
      end
    end
  end
end
