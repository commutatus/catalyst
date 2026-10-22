module CmAdmin
  module Actions
    module ProgressiveFormHelpers
      # The draft record backing the current form context. Looked up by the
      # unique form_id carried in the form (hidden field); created lazily on
      # step submissions if it is missing (e.g. a direct controller POST).
      def progressive_form?
        current_action&.progressive?
      end

      def progressive_draft
        return unless model && current_action && progressive_form?

        @progressive_draft ||= begin
          draft = if params[:form_id].present?
                    CtFormDraft.find_or_initialize_by(owner: Current.user, form_id: params[:form_id])
                  else
                    CtFormDraft.where(
                      owner: Current.user,
                      ar_model_name: model.name,
                      ar_action_name: current_action.name,
                      record_id: (params[:id].presence || 'new').to_s
                    ).order(:created_at).last ||
                      CtFormDraft.new(owner: Current.user, form_id: SecureRandom.uuid)
                  end
          if draft.new_record?
            draft.ar_model_name = model.name
            draft.ar_action_name = current_action.name
            draft.record_id = (params[:id].presence || 'new').to_s
          end
          draft
        end
      end

      def progressive_form_state
        return {} unless progressive_form?

        progressive_draft&.data_hash || {}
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

      # Step navigation renders the wizard in place (no redirects): the form_id
      # stays in a hidden field, so a page refresh — a fresh render — replaces
      # the draft instead of resuming it. Turbo requires form submissions to
      # redirect or answer with a turbo-stream, so step renders are streamed
      # as an in-place update of the page body.
      def progressive_form_responder(form_params)
        resource_identifier
        return if controller.performed?

        if form_params[:target_step].present?
          save_progressive_step_index([form_params[:target_step].to_i, 0].max)
          return render_progressive_step
        end

        step_index = form_params[:step].to_i
        if form_params[:wizard_action_back].present?
          save_progressive_step_index([step_index - 1, 0].max)
          return render_progressive_step
        end

        unless step_valid?(step_index)
          flash.now[:alert] = 'Please correct the errors before continuing'
          return render_progressive_step(status: :unprocessable_entity)
        end

        return advance_to_next_step(step_index) unless last_progressive_step?(step_index)

        resource_responder
        clear_progressive_state if ar_object.errors.empty?
      end

      def save_progressive_step_index(step_index)
        with_progressive_draft { |draft| draft.step_index = step_index }
      end

      def progressive_form_view
        current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
      end

      def clear_progressive_state
        progressive_draft.purge_and_destroy if progressive_draft&.persisted?
      end

      # Every render of a progressive form starts a fresh draft: the owner's
      # previous draft (if any) is replaced, so a refresh clears the wizard
      # state. The generated form_id is carried by the form's hidden field.
      def prepare_progressive_form
        return unless progressive_form?

        CtFormDraft.for_owner(Current.user).destroy_all
        CtFormDraft.create!(
          owner: Current.user,
          form_id: SecureRandom.uuid,
          ar_model_name: model.name,
          ar_action_name: current_action.name,
          record_id: (params[:id].presence || 'new').to_s,
          data: {},
          step_index: 0
        )
      end

      def last_progressive_step?(step_index)
        step_index >= current_action.steps.length - 1
      end

      def advance_to_next_step(step_index)
        save_progressive_step_index(step_index + 1)
        render_progressive_step
      end

      def render_progressive_step(status: :ok)
        if controller.request.format.turbo_stream?
          html = controller.render_to_string(progressive_form_view, formats: [:html])
          controller.render turbo_stream: controller.helpers.turbo_stream.update_all('body', html), status: status
        else
          controller.render(progressive_form_view, status: status)
        end
      end

      def step_valid?(step_index)
        ar_object.valid?
        step = current_action.steps[step_index]
        attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step.field_for_error?(attr) }
        attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
        ar_object.errors.empty?
      end

      private

      # Persists draft mutations, handling the race where two concurrent
      # submissions both try to create the same context row: on a unique-index
      # violation the fresh row is re-loaded and the mutation re-applied once.
      # A second failure is real (not a race), so it is raised rather than
      # retried forever.
      def with_progressive_draft
        yield(progressive_draft)
        progressive_draft.save!
      rescue ActiveRecord::RecordNotUnique
        if @progressive_draft_retried
          @progressive_draft_retried = false
          raise
        else
          @progressive_draft_retried = true
          @progressive_draft = nil
          retry
        end
      end
    end
  end
end
