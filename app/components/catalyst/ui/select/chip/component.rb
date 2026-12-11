module Catalyst
  module UI
    module Select
      module Chip
        class Component < Catalyst::ApplicationComponent
          def initialize(label: nil, value: "")
            @label = label
            @value = value.to_s
          end
        end
      end
    end
  end
end
