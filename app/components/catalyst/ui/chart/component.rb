module Catalyst
  module UI
    module Chart
      # `theme`: nil for the default Catalyst theme, false for none.
      class Component < Catalyst::ApplicationComponent
        def initialize(option:, height: "450px", width: "100%", theme: nil, unit: nil)
          @option = option
          @height = height
          @width = width
          @theme = Catalyst::Charts::Theme.name_for(theme)
          @unit = unit.presence
          @theme_definition = Catalyst::Charts::Theme.find(@theme)
        end

        def style
          "width: #{@width}; height: #{@height}"
        end
      end
    end
  end
end
