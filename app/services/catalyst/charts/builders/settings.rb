module Catalyst
  module Charts
    module Builders
      Settings = Struct.new(
        :type, :vertical, :label, :min, :max, :grades, :x_label, :y_label, :unit, :decimals, :colors,
        :highlight, :palette, :custom_legend
      )
    end
  end
end
