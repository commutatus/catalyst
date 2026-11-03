module CmAdmin
  module Ui
    class InfoTooltipComponent < CmAdmin::ApplicationComponent
      def initialize(text:, placement: :top)
        @text = text
        @placement = validate_inclusion!(:placement, placement, %i[top right bottom left])
      end

      def render?
        @text.present?
      end
    end
  end
end
