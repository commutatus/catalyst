module Catalyst
  module UI
    module Skeleton
      # Placeholder lines shown while a dashboard widget loads its content.
      class ComponentPreview < ViewComponent::Preview
        def playground
          render Component.new
        end
      end
    end
  end
end
