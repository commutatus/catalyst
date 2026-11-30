module Catalyst
  module Actions
    module ProgressiveForms
      class Clear < Base
        def call
          Catalyst::FormDraft.find_by(form_id: params[:form_id], owner: ::Current.user)&.destroy if params[:form_id].present?
          head(:ok)
        end
      end
    end
  end
end
