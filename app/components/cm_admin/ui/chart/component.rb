module CmAdmin
  module UI
    module Chart
      # Renders an ECharts chart from an option hash (see CmAdmin::Charts::OptionBuilder), drawn by the
      # `chart` Stimulus controller. `theme` names a theme file (see CmAdmin::Charts::Theme): the CmAdmin
      # theme when nil, none when false. `unit` is appended to values in the tooltip.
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
