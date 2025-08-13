require_relative 'actions/blocks'

module CmAdmin
  module Models
    class Dashboard < Action
      attr_accessor :page_title, :page_description, :partial, :view_type, :icon_name

      def initialize(attributes = {}, &block)
        super
        self.icon_name ||= 'fa fa-dashboard'
        self.verb = :get
        self.action_type = :dashboard
      end
    end
  end
end
