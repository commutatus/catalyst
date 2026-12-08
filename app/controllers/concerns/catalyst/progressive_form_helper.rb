module Catalyst
  module ProgressiveFormHelper
    extend ActiveSupport::Concern

    def clear_progressive_form
      run_action(Catalyst::Actions::ProgressiveForms::Clear, params)
    end
  end
end
