module CmAdmin
  module Models
    class Chart
      attr_accessor :field_name, :title, :description, :chart_type, :display_if, :col_size, :html_attrs, :options, :x_label, :y_label, :legends,
                    :chart_attrs

      def initialize(field_name, attributes = {})
        @field_name = field_name
        attributes.each do |key, value|
          send("#{key}=", value)
        end
        self.display_if ||= ->(_arg) { true }
        set_default_values
      end

      def set_default_values
        self.title ||= @field_name.to_s.titleize
        self.chart_type ||= :line_chart
        self.col_size ||= 12
        self.html_attrs ||= {}
        self.x_label ||= 'X'
        self.y_label ||= 'Y'
        self.chart_attrs ||= { options: {} }
        self.chart_attrs.deep_merge!(options: { legend: legends.presence || { orient: 'vertical', right: true } })
      end
    end
  end
end
