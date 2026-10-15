module CmAdmin
  module ProgressiveFormHelper
    extend ActiveSupport::Concern

    def clear_progressive_form
      model_name = params[:model_name]
      action_name = params[:action_name]
      return head(:ok) unless model_name && action_name

      model = CmAdmin::Model.find_by(name: model_name.classify)
      action = CmAdmin::Models::Action.find_by(model, name: action_name) if model
      return head(:ok) unless model && action

      draft = CtFormDraft.find_by(
        owner: Current.user,
        ar_model_name: model.name,
        ar_action_name: action.name,
        record_id: (params[:record_id].presence || 'new').to_s
      )
      draft&.purge_and_destroy
      head :ok
    end

    def save_progressive_form
      @model = CmAdmin::Model.find_by(name: params[:model_name].classify) if params[:model_name].present?
      @current_action = CmAdmin::Models::Action.find_by(@model, name: params[:action_name]) if @model && params[:action_name].present?
      return head(:ok) unless @model && @current_action

      params[:id] = params[:record_id] if params[:record_id].present?
      if actions_service.progressive_form?
        if params[:target_step].present?
          # Explicit jumps (jump_to_step / error links) may move backwards.
          actions_service.save_progressive_step_index([params[:target_step].to_i, 0].max)
        elsif params[:step].present?
          # Autosave requests can arrive stale (e.g. an in-flight saveOnLeave
          # from the previous step) and must not regress the draft step.
          index = [params[:step].to_i, 0].max
          saved = actions_service.saved_progressive_step_index
          actions_service.save_progressive_step_index(index) if saved.blank? || index >= saved
        end
      end
      model_key = @model.name.underscore
      actions_service.progressive_form_attributes(params.slice(:step, model_key))
      head :ok
    end
  end
end
