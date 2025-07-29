module CmAdmin
  module ViewHelpers
    module DashboardHelper
      # No self.included hook needed here - will be handled by engine.rb

      # Define a dashboard inline in a view
      def dashboard(name, options = {}, &block)
        dashboard = CmAdmin::Models::Dashboard.new(name)
        dashboard.instance_eval(&block) if block_given?

        # Register the dashboard if requested
        CmAdmin.register_dashboard(dashboard) if options[:register]

        # If auto-render is true (default), render the dashboard immediately
        if options.fetch(:auto_render, true)
          # Use the module method directly since DashboardDisplayHelper is now a module
          show_dashboard(dashboard)
        else
          dashboard
        end
      end

      # Render an existing dashboard by name or object
      def render_dashboard(name_or_dashboard, options = {})
        dashboard = if name_or_dashboard.is_a?(CmAdmin::Models::Dashboard)
                      name_or_dashboard
                    else
                      CmAdmin.find_dashboard(name_or_dashboard)
                    end

        return content_tag(:div, "Dashboard not found", class: "alert alert-warning") unless dashboard

        # Use module method directly
        show_dashboard(dashboard)
      end

      # Define a standalone widget for inline use
      def dashboard_widget(name, options = {}, &block)
        widget = CmAdmin::Models::Widget.new(name, options)
        widget.instance_eval(&block) if block_given?

        # Use module method directly
        render_widget(widget)
      end

      # Define a standalone section for inline use
      def dashboard_section(title, options = {}, &block)
        widget = CmAdmin::Models::Widget.new("temp_widget_#{SecureRandom.hex(4)}")
        section = widget.cm_section(title, options, &block)

        # Use module method directly
        render_section(section)
      end

      # Render dashboard blocks from the action context
      def render_dashboard_blocks(action)
        return '' unless action && action.respond_to?(:dashboard_blocks)
        return '' if action.dashboard_blocks.empty?
        
        content_tag :div, class: 'dashboard-container' do
          action.dashboard_blocks.map do |block|
            render_dashboard_from_block(block)
          end.join.html_safe
        end
      end
      
      # Render a dashboard from a stored block
      def render_dashboard_from_block(block)
        return '' unless block
        
        # Execute the block in the helper context to capture dashboard definitions
        dashboard_content = nil
        
        # Use instance_exec to evaluate the block in the current context
        dashboard_content = capture do
          instance_exec(&block)
        end
        
        dashboard_content.html_safe
      end

      # Helper method to render dashboards in the current action context
      def show_action_dashboards(action = nil, _options = {})
        action ||= @action
        return '' unless action&.respond_to?(:dashboard_blocks) && !action.dashboard_blocks.empty?
        
        content_tag(:div, class: 'cm-dashboard-container mt-3 mb-4') do
          action.dashboard_blocks.map do |block|
            # Create a temporary context for dashboard evaluation
            dashboard_content = capture do
              # Evaluate the dashboard block in the current context
              instance_eval(&block)
            end
            dashboard_content
          end.join.html_safe
        end
      end
    end
  end
end
