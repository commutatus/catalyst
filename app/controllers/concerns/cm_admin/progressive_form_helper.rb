module CmAdmin
  module ProgressiveFormHelper
    extend ActiveSupport::Concern

    def clear_progressive_form
      model_name = params[:model_name]
      action_name = params[:action_name]
      return head(:ok) unless model_name && action_name

      prefix = "#{CmAdmin::Actions::ProgressiveFormHelpers::SESSION_KEY_PREFIX}_#{model_name}_#{action_name}_#{params[:record_id] || 'new'}"
      session.delete(:"#{prefix}")
      session.delete(:"#{prefix}_step")
      head :ok
    end
  end
end
