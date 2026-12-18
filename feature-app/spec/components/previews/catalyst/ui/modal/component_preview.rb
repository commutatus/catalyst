module Catalyst
  module UI
    module Modal
      class ComponentPreview < ViewComponent::Preview
        # The modal is rendered already open so it is visible in the preview.
        # @param title text
        # @param size select { choices: [sm, md, lg, xl, fullscreen] }
        # @param scrollable toggle
        def playground(title: "Delete record", size: :md, scrollable: false)
          render_with_template(locals: {title:, size: size.to_sym, scrollable:})
        end

        def custom_header
          render_with_template
        end
      end
    end
  end
end
