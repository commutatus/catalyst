module Catalyst
  module UI
    module Select
      module Option
        class ComponentPreview < ViewComponent::Preview
          # @param label text
          # @param value text
          # @param selected toggle
          # @param multiple toggle
          # @param badge_class select { choices: [[None, ""], ct-badge-blue, ct-badge-yellow, ct-badge-orange, ct-badge-purple, ct-badge-cyan, ct-badge-green, ct-badge-gray, ct-badge-red] }
          def playground(label: "Draft", value: "draft", selected: false, multiple: false, badge_class: "")
            render Component.new(label:, value:, selected:, multiple:, badge_class:)
          end
        end
      end
    end
  end
end
