module CmAdmin
  module Dashboard
    extend ActiveSupport::Concern

    # Include this concern in any class where you want to use dashboard functionality
    included do
      include CmAdmin::DSL::DashboardMethods
    end

    module ClassMethods
      # Class-level dashboard methods can go here
      def cm_dashboard(&block)
        instance_exec(&block) if block_given?
      end
    end

    # Forward dashboard rendering to the helper following MVC separation principles
    # View helpers handle all rendering, concerns define structure
    def render_dashboard_for(dashboard_or_name, options = {})
      # Find or use the provided dashboard
      dashboard = if dashboard_or_name.is_a?(CmAdmin::Models::Dashboard)
                    dashboard_or_name
                  else
                    CmAdmin.find_dashboard(dashboard_or_name)
                  end

      # Use the view context's helper methods to render
      view_context.show_dashboard(dashboard, options)
    end
  end
end
