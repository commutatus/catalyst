module CmAdmin
  module Models
    class Tab
      attr_accessor :nav_item_name, :custom_action, :display_if, :show_count

      def initialize(nav_item_name, custom_action, display_if, show_count)
        @nav_item_name = nav_item_name
        @custom_action = custom_action
        @display_if = display_if || lambda { |arg| true }
        @show_count = show_count
      end
    end
  end
end
