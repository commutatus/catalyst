module CmAdmin
  module Models
    class Group
      attr_accessor :name, :icon_name, :icon_style

      def initialize(name, attributes = {})
        @name = name
        set_default_values
        attributes.each do |key, value|
          instance_variable_set("@#{key}", value)
        end
      end

      def set_default_values
        self.icon_name ||= 'fa fa-folder'
        self.icon_style ||= ''
      end
    end
  end
end
