module Catalyst
  module UI
    module Select
      module Chip
        class ComponentPreview < ViewComponent::Preview
          # @param label text
          # @param value text
          def playground(label: "Draft", value: "draft")
            render Component.new(label:, value:)
          end
        end
      end
    end
  end
end
