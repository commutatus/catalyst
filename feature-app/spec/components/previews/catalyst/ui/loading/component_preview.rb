module Catalyst
  module UI
    module Loading
      class ComponentPreview < ViewComponent::Preview
        # @param text text
        def playground(text: "Loading…")
          render Component.new(text:)
        end

        def icon_only
          render Component.new
        end
      end
    end
  end
end
