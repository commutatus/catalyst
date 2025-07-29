module CmAdmin
  module Models
    class Dashboard
      attr_accessor :name, :options, :widgets

      def initialize(name, options = {})
        @name = name
        @options = options || {}
        @widgets = {}
      end

      # Define a new widget for this dashboard
      def widget(name, options = {}, &block)
        @widgets[name] = Widget.new(name, options)
        @widgets[name].instance_eval(&block) if block_given?
        @widgets[name]
      end

      # Class method to define a dashboard
      def self.define(name, options = {}, &block)
        dashboard = new(name, options)
        dashboard.instance_eval(&block) if block_given?
        CmAdmin.register_dashboard(dashboard)
        dashboard
      end
    end
  end
end
