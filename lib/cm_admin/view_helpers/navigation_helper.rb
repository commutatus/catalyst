require 'pagy'

module CmAdmin
  module ViewHelpers
    module NavigationHelper # rubocop:disable Metrics/ModuleLength
      include Pagy::Frontend

      def navigation_links(navigation_type)
        if CmAdmin.config.sidebar.present?
          custom_navigation_links(navigation_type, CmAdmin.config.sidebar)
        else
          default_navigation_links(navigation_type)
        end
      end

      private

      def default_navigation_links(navigation_type)
        CmAdmin.config.cm_admin_models.map do |model| # rubocop:disable Metrics/BlockLength
          next unless model.is_visible_on_sidebar

          path = "#{CmAdmin::Engine.mount_path}/#{model.name.underscore.pluralize}"

          if policy([:cm_admin, model.name.classify.constantize]).index?
            if navigation_type == 'sidebar'
              content_tag(:a, href: path) do
                content_tag(:div, class: 'menu-item') do
                  content_tag(:span, class: 'menu-icon') do
                    concat tag.i class: model.icon_name.to_s
                  end +
                    model.model_name.titleize.pluralize
                end
              end
            elsif navigation_type == 'quick_links'
              content_tag(:a, href: path, class: 'visible') do
                content_tag(:div, class: 'result-item') do
                  content_tag(:div, class: 'result-text') do
                    content_tag(:span, class: 'result-icon') do
                      concat tag.i class: model.icon_name.to_s
                    end +
                      content_tag(:span) do
                        model.model_name.titleize.pluralize
                      end
                  end
                end
              end
            end
          end
        end.join.html_safe
      end

      # Custom Navbar Code
      def custom_navigation_links(navigation_type, sidebar = []) # rubocop:disable Metrics/CyclomaticComplexity,Metrics/PerceivedComplexity
        sidebar.filter_map do |main_item|
          @sidebar_model = nil
          next unless display_item?(main_item)
      
          path = main_item[:children].present? ? collapse_path(main_item) : { href: route_exists?(main_item[:path]) }
      
          if navigation_type == 'sidebar'
            content_tag(:a, path) do
              content_tag(:div, class: 'menu-item') do
                content_tag(:span, class: 'menu-icon') { tag.i(class: main_item[:icon_name] || @sidebar_model&.icon_name || 'fas fa-cogs') } +
                content_tag(:span, main_item[:display_name] || @sidebar_model&.display_name) + content_tag(:span) +
                (main_item[:children].present? ? tag.i(class: 'sidebar-dropdown-svg fa fa-chevron-down') : ''.html_safe)
              end +
              generate_sub_menu(main_item)
            end
          elsif navigation_type == 'quick_links'
            (main_item[:children] || [main_item]).filter_map do |item|
              next unless item[:display_if]&.call(current_user)
          
              content_tag(:a, href: route_exists?(item[:path]), class: 'visible') do
                content_tag(:div, class: 'result-item') do
                  content_tag(:span) { tag.i(class: item[:icon_name] || @sidebar_model&.icon_name || 'fas fa-cogs') } +
                  content_tag(:span, item[:display_name] || @sidebar_model&.display_name)
                end
              end
            end
          end
        end.join.html_safe
      end 
      
      #Helper Methods
      def display_item?(main_item)
        return true if main_item[:children]&.any? { |sub_item| display_item?(sub_item) }
        return @sidebar_model if main_item[:path]&.start_with?('cm_') && policy_check(main_item)
        return true if main_item[:display_if]&.call(current_user)
        return true if main_item[:display_if].nil? && !main_item[:path]&.start_with?('cm_')
        false
      end
      
      def policy_check(main_item)
        @sidebar_model = CmAdmin::Model.find_by(name:main_item[:path].to_s.split('_')[2..-2].join('_').classify)
        action_name = main_item[:path].to_s.split('_')[1]
        policy([:cm_admin,@model&.name.constantize]).send("#{action_name}?")? @sidebar_model : false
      end
      
      def collapse_path(main_item)
        {
          'data-bs-toggle' => 'collapse',
          'href' => "##{main_item[:display_name].classify}Collapse",
          'role' => 'button',
          'aria-expanded' => 'false',
          'aria-controls' => "##{main_item[:display_name].classify}Collapse"
        }
      end
      
      def generate_sub_menu(sidebar_item)
        return ''.html_safe unless sidebar_item[:children].present?
      
        sub_menu = sidebar_item[:children].filter_map { |sub_item| sub_menu_link(sub_item) }.join.html_safe
        content_tag(:div, id: "#{sidebar_item[:display_name].classify}Collapse", class: 'collapse sidebar-item-submenu') do
          sub_menu
        end
      end
      
      def sub_menu_link(sub_item)
        return unless sub_item[:display_if].nil? || sub_item[:display_if].call(current_user)
      
        content_tag(:a, href: route_exists?(sub_item[:path])) do
          content_tag(:div, class: 'menu-item') do
            content_tag(:span, class: 'menu-icon') { tag.i(class: sub_item[:icon_name] || 'fas fa-cogs') } +
            content_tag(:span, sub_item[:display_name])
          end
        end
      end
      
      def route_exists?(path)
        return cm_admin.send(path.to_sym) if path.start_with?('cm_')
        return send(path.to_sym) if Rails.application.routes.url_helpers.method_defined?(path.to_sym)
        URI.parse(path).scheme ? URI.parse(path) : URI.parse("https://#{path}")
      end
    end
  end
end
