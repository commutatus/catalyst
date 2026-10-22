module CmAdmin
  module ProgressiveFormHelper
    extend ActiveSupport::Concern

    def clear_progressive_form
      return head(:ok) if params[:form_id].blank?

      CtFormDraft.find_by(form_id: params[:form_id], owner: Current.user)&.purge_and_destroy
      head :ok
    end
  end
end
