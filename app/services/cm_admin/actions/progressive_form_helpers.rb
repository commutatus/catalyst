module CmAdmin
  module Actions
    module ProgressiveFormHelpers
      def progressive_form?
        current_action&.progressive?
      end

      # The draft record for the current form context (model + action +
      # record id + user). Built lazily; only persisted when a draft write
      # happens (autosave, step navigation or a final submit).
      def progressive_draft
        return unless model && current_action

        @progressive_draft ||= CtFormDraft.find_or_initialize_for(
          Current.user,
          ar_model_name: model.name,
          ar_action_name: current_action.name,
          record_id: params[:id] || 'new'
        )
      end

      def progressive_form_state
        return {} unless model && current_action

        progressive_draft.data_hash
      end

      def progressive_form_attributes(form_params)
        attributes = if form_params.key?(model.name.underscore)
                       resource_params(form_params).to_h
                     else
                       {}
                     end
        scalar_attributes, file_attributes = attributes.partition { |_key, value| !file_value?(value) }
        state = progressive_form_state.merge(scalar_attributes.to_h).stringify_keys
        with_progressive_draft do |draft|
          draft.stage_files!(file_attributes.to_h) if file_attributes.any?
          draft.data = state
          draft.saved_at = Time.current
        end
        state
      end

      # Uploaded files cannot be stored in the draft JSON directly, so they are
      # staged on the CtFormDraft record as ActiveStorage blobs instead.
      def file_value?(value)
        return true if value.is_a?(ActionDispatch::Http::UploadedFile)

        value.is_a?(Array) && value.any? { |item| item.is_a?(ActionDispatch::Http::UploadedFile) }
      end

      def progressive_form_params(form_params)
        record = model.ar_model.name.classify.constantize.new(progressive_form_state)
        record.assign_attributes(progressive_form_attributes(form_params))
        progressive_draft&.restore_attachments(record)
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
        with_progressive_draft { |draft| draft.step_index = step_index }
      end

      def saved_progressive_step_index
        progressive_draft&.step_index if progressive_draft&.persisted?
      end

      def progressive_form_view
        current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
      end

      def clear_progressive_state
        progressive_draft.destroy if progressive_draft&.persisted?
      end

      def store_progressive_errors
        with_progressive_draft { |draft| draft.error_report = ar_object.errors.messages }
      end

      def restore_progressive_errors(record)
        stored = progressive_draft.error_report
        return record unless stored.is_a?(Hash) && stored.present?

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
        with_progressive_draft { |draft| draft.error_report = remaining }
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

      private

      # Persists draft mutations, handling the race where two concurrent
      # autosaves both try to create the same context row: on a unique-index
      # violation the fresh row is re-loaded and the mutation re-applied.
      def with_progressive_draft
        yield(progressive_draft)
        progressive_draft.save!
      rescue ActiveRecord::RecordNotUnique
        @progressive_draft = nil
        retry
      end
    end
  end
end
