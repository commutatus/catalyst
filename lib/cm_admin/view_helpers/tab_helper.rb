module CmAdmin
  module ViewHelpers
    module TabHelper
      def self.included(base)
        base.class_eval do
          def tab(name, &block)
            content_tag(:div, capture(&block), class: "tab-content #{name}")
          end

          def tab_dashboard(name, &block)
            content_tag(:div, render_tab_dashboard(block), class: "tab-dashboard #{name}")
          end

          # Add dashboard support to tabs
          def render_tab_dashboard(block)
            return unless block

            dashboard_content = capture do
              instance_exec(&block)
            end

            dashboard_content.html_safe
          end
        end
      end
    end
  end
end
