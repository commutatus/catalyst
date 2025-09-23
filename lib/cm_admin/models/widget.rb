module CmAdmin
  module Models
    class Widget
      attr_accessor :field_name, :field_type, :chart_type, :display_if, :col_size, :html_attrs, :partial, :options

      def initialize(field_name, attributes = {}, &block)
        @field_name = field_name
        set_default_values
        attributes.each do |key, value|
          send("#{key}=", value)
        end
        self.display_if ||= ->(_arg) { true } 
      end

      def set_default_values
        self.chart_type ||= :line
        self.col_size ||= 12
        self.html_attrs ||= {}
        self.options ||= {}
      end
    end
  end
end
