module CmAdmin
  module UI
    module Chart
      # `theme`: nil for the default CmAdmin theme, false for none.
      class Component < CmAdmin::ApplicationComponent
        def initialize(option:, height: "450px", width: "100%", theme: nil, unit: nil)
          @option = option
          @height = height
          @width = width
          @theme = CmAdmin::Charts::Theme.name_for(theme)
          @unit = unit.presence
          @theme_definition = CmAdmin::Charts::Theme.find(@theme)
        end

        def style
          "width: #{@width}; height: #{@height}"
        end
      end
    end
  end
end
