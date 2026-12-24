module Catalyst
  module Actions
    module ProgressiveFormHelpers
      ATTACHMENT_DESTROY_IDS_KEY = "_ct_attachment_destroy_ids".freeze

      def progressive_form?
        current_action&.progressive?
      end

      def progressive_draft
        return unless model && current_action && progressive_form?

        @progressive_draft ||= begin
          draft = if params[:form_id].present?
            requested_progressive_draft
          else
            Catalyst::FormDraft.where(
              owner: ::Current.user,
              ar_model_name: model.name,
              ar_action_name: current_action.name,
              record_id: progressive_record_id
            ).order(:created_at).last ||
              Catalyst::FormDraft.new(owner: ::Current.user, form_id: SecureRandom.uuid)
          end
          if draft.new_record?
            draft.ar_model_name = model.name
            draft.ar_action_name = current_action.name
            draft.record_id = progressive_record_id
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
        attributes = if form_params.key?(model.ar_model.model_name.param_key)
          resource_params(form_params).to_h
        else
          {}
        end
        scalar_attributes, file_attributes = attributes.partition { |_key, value| !file_value?(value) }
        state = progressive_form_state.merge(scalar_attributes.to_h).stringify_keys
        destroy_ids = (progressive_attachment_destroy_ids + Array(form_params["attachment_destroy_ids"])).map(&:to_s).uniq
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
        record = model.ar_model.new
        record.assign_attributes(progressive_form_attributes(form_params))
        progressive_draft&.restore_attachments(record)
        assign_instance_variable(:@ar_object, record)
      end

      def progressive_form_view
        (current_action.name == "new") ? "/catalyst/main/new" : "/catalyst/main/edit"
      end

      def clear_progressive_state
        progressive_draft.destroy if progressive_draft&.persisted?
      end

      def prepare_progressive_form
        return unless progressive_form?

        Catalyst::FormDraft.for_owner(::Current.user).destroy_all
        Catalyst::FormDraft.create!(
          owner: ::Current.user,
          form_id: SecureRandom.uuid,
          ar_model_name: model.name,
          ar_action_name: current_action.name,
          record_id: progressive_record_id,
          data: {},
          step_index: 0
        )
      end

      # Persists the accumulated draft state to the record and responds like a
      # regular create/update, but keeps progressive semantics: the draft is
      # cleared on success and failures re-render the current step.
      def progressive_save_resource
        return respond(**progressive_save_failure_formats) unless Catalyst::Authorization.save_within_scope(ar_object, scoped_records_source)

        clear_progressive_state
        redirect_url = append_ct_bc_to_redirect_url(save_redirect_url)
        attachment_destroy_ids = (Array(params["attachment_destroy_ids"]) + progressive_attachment_destroy_ids).uniq
        ActiveStorage::Attachment.where(id: attachment_destroy_ids, record: attachment_destruction_records).destroy_all if attachment_destroy_ids.any?
        message = save_success_message
        reload_url = append_ct_bc_to_redirect_url(ct_path(:edit, model, ar_object)) if params["commit_action"] == "save_and_continue"
        respond(
          html: {redirect_to: redirect_url, allow_other_host: current_action.redirect_to.present?, flash: {success: message}},
          json: {json: {message:, data: {id: ar_object&.id, name: record_name}, reload_url:}, status: :ok}
        )
      rescue => e
        message = save_error_message(e)
        respond(
          html: {redirect_to: request.referrer || ct_path(:index, model), alert: message},
          json: {json: {message:}, status: :unprocessable_entity}
        )
      end

      private

      def requested_progressive_draft
        draft = Catalyst::FormDraft.find_or_initialize_by(owner: ::Current.user, form_id: params[:form_id])
        return draft if draft.new_record?

        same_form = draft.ar_model_name == model.name && draft.ar_action_name == current_action.name
        return draft if same_form && draft.record_id == progressive_record_id

        fresh_progressive_draft
      end

      # An edit page opened with a slug or formatted id submits to the record's primary key.
      def progressive_record_id
        return "new" if current_action.name == "new" || params[:id].blank?

        @progressive_record_id ||= ar_object&.id&.to_s || fetch_ar_object(model.ar_model, params[:id]).id.to_s
      end

      def progressive_save_failure_formats
        flash.now[:alert] = "Please correct the errors before continuing"
        {
          html: {render: progressive_form_view, status: :unprocessable_entity},
          json: {json: {message: ar_object.errors.full_messages.join(",")}, status: :unprocessable_entity}
        }
      end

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
        Catalyst::FormDraft.new(
          owner: ::Current.user,
          form_id: SecureRandom.uuid,
          ar_model_name: model.name,
          ar_action_name: current_action.name,
          record_id: progressive_record_id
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
