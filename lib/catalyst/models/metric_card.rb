module Catalyst
  module Models
    class MetricCard
      include WidgetDataSource

      attr_accessor :field_name, :title, :description, :display_if, :col_size, :html_attrs, :partial, :align

      def initialize(field_name, attributes = {}, &block)
        @field_name = field_name
        @data_block = block
        attributes.each do |key, value|
          send(:"#{key}=", value)
        end
        self.display_if ||= ->(_arg) { true }
        set_default_values
      end

      def set_default_values
        self.title ||= field_name.to_s.titleize
        self.col_size ||= 6
        self.html_attrs ||= {}
      end
    end
  end
end
