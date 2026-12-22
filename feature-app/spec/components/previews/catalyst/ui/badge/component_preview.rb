module Catalyst
  module UI
    module Badge
      class ComponentPreview < ViewComponent::Preview
        # @param label text
        # @param color select { choices: [gray, blue, yellow, orange, purple, cyan, green, red] }
        # @param helper_text text
        def playground(label: "APPROVED", color: :green, helper_text: "Approved by the finance team")
          render Component.new(label:, color: color.to_sym, helper_text:)
        end

        def colors
          render_with_template(locals: {colors: Component::COLORS})
        end

        def with_custom_badge_class
          render Component.new(label: "CUSTOM", badge_class: "ct-badge-purple")
        end
      end
    end
  end
end
