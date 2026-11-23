module Catalyst
  module Models
    class Chart
      include WidgetDataSource

      attr_accessor :field_name, :title, :description, :chart_type, :display_if, :col_size, :html_attrs, :options, :x_label, :y_label, :legends,
        :chart_attrs, :unit, :decimals, :colors, :date_format, :highlight, :animation

      BUILDER_ATTRIBUTES = %i[x_label y_label unit decimals colors date_format highlight animation].freeze

      def initialize(field_name, attributes = {}, &block)
        @field_name = field_name
        @data_block = block
        attributes.each do |key, value|
          send(:"#{key}=", value)
        end
        set_default_values
      end

      def set_default_values
        self.title ||= field_name.to_s.titleize
        self.chart_type ||= :line_chart
        self.col_size ||= 12
        self.html_attrs ||= {}
        self.chart_attrs ||= {options: {}}
        self.display_if ||= ->(_arg) { true }
      end

      def builder_attrs
        BUILDER_ATTRIBUTES.index_with { |name| public_send(name) }.compact.merge(chart_attrs)
      end
    end
  end
end
