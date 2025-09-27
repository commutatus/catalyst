module CmAdmin
    module Models
      class MetricCard
        attr_accessor :field_name, :title, :description, :display_if, :col_size, :html_attrs, :partial
  
        def initialize(field_name, attributes = {}, &block)
          @field_name = field_name
          attributes.each do |key, value|
            send("#{key}=", value)
          end
          self.display_if ||= ->(_arg) { true } 
          set_default_values
        end
  
        def set_default_values
          self.col_size ||= 6
          self.html_attrs ||= {}
        end
      end
    end
end