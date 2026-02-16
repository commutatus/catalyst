module CmAdmin
  module Models
    class Widget
      attr_accessor :field_name, :field_type, :chart_type, :display_if, :col_size, :html_attrs, :partial, :options,
                    :x_label, :y_label, :description, :title

      def initialize(field_name, attributes = {})
        @field_name = field_name
        attributes.each do |key, value|
          send("#{key}=", value)
        end
        self.display_if ||= ->(_arg) { true }
        set_default_values
      end

      def set_default_values
        self.chart_type ||= :line
        self.col_size ||= 12
        self.html_attrs ||= {}
        self.options ||= {}
        self.x_label ||= 'X'
        self.y_label ||= 'Y'
        set_options
      end

      def set_options
        options[:xAxis] = { name: x_label }
        options[:yAxis] = { name: y_label }
      end
    end
  end
end
