module CmAdmin
  module Models
    class NestedFormLayout
      attr_accessor :layout_type, :fields

      def initialize(layout_type, attributes = {})
        @layout_type = layout_type
        set_default_values
        attributes.each do |key, value|
          send("#{key}=", value)
        end
      end

      def set_default_values
        self.fields = []
      end
    end
  end
end
