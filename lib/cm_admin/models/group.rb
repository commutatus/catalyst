module CmAdmin
  module Models
    class Group
      attr_accessor :name, :icon_name, :icon_style
      
      def initialize(name, icon_name: nil, icon_style: nil)
        @name = name
        @icon_name = icon_name || 'fa fa-folder'
        @icon_style = icon_style
      end
    end
  end
end
