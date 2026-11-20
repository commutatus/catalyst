module CmAdmin
  module ProgressiveFormHelper
    extend ActiveSupport::Concern

    def clear_progressive_form
      run_action(CmAdmin::Actions::ProgressiveForms::Clear, params)
    end
  end
end
