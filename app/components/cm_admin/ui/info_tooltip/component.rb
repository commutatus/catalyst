module CmAdmin
  module UI
    module InfoTooltip
      class Component < CmAdmin::ApplicationComponent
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
end
