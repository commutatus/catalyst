module CmAdmin
  module Actions
    module ProgressiveFormHelpers # rubocop:disable Metrics/ModuleLength
      ATTACHMENT_DESTROY_IDS_KEY = '_cm_attachment_destroy_ids'.freeze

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

        (progressive_draft&.data_hash || {}).except(ATTACHMENT_DESTROY_IDS_KEY)
      end

      def progressive_attachment_destroy_ids
        return [] unless progressive_form?

        Array(progressive_draft&.data_hash&.[](ATTACHMENT_DESTROY_IDS_KEY)).map(&:to_s)
      end

      def progressive_form_attributes(form_params)
        attributes = if form_params.key?(model.name.underscore)
                       resource_params(form_params).to_h
                     else
                       {}
                     end
        scalar_attributes, file_attributes = attributes.partition { |_key, value| !file_value?(value) }
        state = progressive_form_state.merge(scalar_attributes.to_h).stringify_keys
        destroy_ids = (progressive_attachment_destroy_ids + Array(form_params['attachment_destroy_ids'])).map(&:to_s).uniq
        with_progressive_draft do |draft|
          draft.stage_files!(file_attributes.to_h) if file_attributes.any?
          draft.data = destroy_ids.any? ? state.merge(ATTACHMENT_DESTROY_IDS_KEY => destroy_ids) : state
        end
        state
      end

      def file_value?(value)
        return true if value.is_a?(ActionDispatch::Http::UploadedFile)

        value.is_a?(Array) && value.any? { |item| item.is_a?(ActionDispatch::Http::UploadedFile) }
      end

      def progressive_form_params(form_params)
        record = model.ar_model.name.classify.constantize.new
        record.assign_attributes(progressive_form_attributes(form_params))
        progressive_draft&.restore_attachments(record)
        assign_ivar(:@ar_object, record)
      end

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
          controller.render turbo_stream: controller.helpers.turbo_stream.update_all('body', html), status:
        else
          controller.render(progressive_form_view, status:)
        end
      end

      def step_valid?(step_index)
        ar_object.valid?
        step = current_action.steps[step_index]
        return false unless step

        attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step.field_for_error?(attr) }
        attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
        ar_object.errors.empty?
      end

      private

      def with_progressive_draft
        yield(progressive_draft)
        progressive_draft.save!
      rescue ActiveRecord::RecordNotUnique
        if @progressive_draft_retried
          @progressive_draft_retried = false
          purge_unsaved_staged_blobs
          @progressive_draft = fresh_progressive_draft
          yield(@progressive_draft)
          @progressive_draft.save!
        else
          @progressive_draft_retried = true
          purge_unsaved_staged_blobs
          @progressive_draft = nil
          retry
        end
      end

      def fresh_progressive_draft
        CtFormDraft.new(
          owner: Current.user,
          form_id: SecureRandom.uuid,
          ar_model_name: model.name,
          ar_action_name: current_action.name,
          record_id: (params[:id].presence || 'new').to_s
        )
      end

      def purge_unsaved_staged_blobs
        return unless @progressive_draft&.new_record?

        blob_ids = @progressive_draft.staged_attachments.values.flatten.compact.uniq
        ActiveStorage::Blob.where(id: blob_ids).find_each(&:purge)
      end
    end
  end
end
