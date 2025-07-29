module CmAdmin
  module DSL
    module DashboardMethods
      # Define a dashboard inline
      def dashboard(name, options = {}, &block)
        dashboard = CmAdmin::Models::Dashboard.new(name)
        dashboard.instance_eval(&block) if block_given?

        # Register the dashboard if requested
        CmAdmin.register_dashboard(dashboard) if options[:register]

        dashboard
      end

      # Render an existing dashboard by name
      def render_dashboard(name_or_dashboard, options = {})
        dashboard = if name_or_dashboard.is_a?(CmAdmin::Models::Dashboard)
                      name_or_dashboard
                    else
                      CmAdmin.find_dashboard(name_or_dashboard)
                    end

        return content_tag(:div, "Dashboard not found", class: "alert alert-warning") unless dashboard

        # Use the included helper method to render the dashboard
        # This will work because the module is included in the view context
        if respond_to?(:show_dashboard)
          show_dashboard(dashboard, options)
        else
          # Fallback for when the helper methods aren't available directly
          content_tag(:div, "Dashboard display helpers not available in this context", class: "alert alert-danger")
        end
      end
    end
  end
end
