module Catalyst
  module UI
    module Select
      module Option
        class ComponentPreview < ViewComponent::Preview
          # @param label text
          # @param value text
          # @param selected toggle
          # @param multiple toggle
          def playground(label: "Draft", value: "draft", selected: false, multiple: false)
            render Component.new(label:, value:, selected:, multiple:)
          end
        end
      end
    end
  end
end
