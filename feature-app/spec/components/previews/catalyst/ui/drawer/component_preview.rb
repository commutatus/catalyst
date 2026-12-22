module Catalyst
  module UI
    module Drawer
      class ComponentPreview < ViewComponent::Preview
        # The drawer is rendered already open so it is visible in the preview.
        # @param title text
        # @param placement select { choices: [end, start] }
        def playground(title: "New Blog", placement: :end)
          render_with_template(locals: {title:, placement: placement.to_sym})
        end
      end
    end
  end
end
