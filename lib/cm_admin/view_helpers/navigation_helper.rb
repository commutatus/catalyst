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
                    I18n.t(model.model_name.titleize.pluralize, default: model.model_name.titleize.pluralize)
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
                        I18n.t(model.model_name.titleize.pluralize, default: model.model_name.titleize.pluralize)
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
          @policy_model = nil
          next unless should_display_item?(main_item)

          path = main_item[:children].present? ? collapse_path(main_item) : { href: get_route(main_item[:path], main_item[:query]) }
          recognized_path = main_item[:path].present? && main_item[:path].start_with?('cm_') ? cm_recognize_path(main_item[:path]) : {}
          current_path = get_route(main_item[:path]).present? && request.params.dig(:tab_id) == (recognized_path[:controller].to_s + '#' + recognized_path[:action].to_s).gsub("/", "_").gsub("#", "_") ? 'selected-item' : ''

          if navigation_type == 'sidebar'
            name = main_item[:display_name] || @policy_model&.formatted_name.pluralize
            content_tag(:a, path) do
              content_tag(:div, class: "menu-item #{current_path}") do
                content_tag(:span, class: 'menu-icon') { tag.i(class: main_item[:icon_name] || @policy_model&.icon_name || 'fa fa-th-large') } +
                content_tag(:span, 
                I18n.t(name, default: name),
                { class: 'menu-name', 
                  title: I18n.t(name, default: name) }) + content_tag(:span) +
                  (main_item[:children].present? ? tag.i(class: 'sidebar-dropdown-svg fa fa-chevron-down') : ''.html_safe)
              end +
                generate_sub_menu(main_item)
            end
          elsif navigation_type == 'quick_links'
            (main_item[:children] || [main_item]).filter_map do |item|
              next unless should_display_item?(item)

              content_tag(:a, href: get_route(item[:path], item[:query]), class: 'visible') do
                content_tag(:div, class: 'result-item') do
                  content_tag(:span) { tag.i(class: item[:icon_name] || @policy_model&.icon_name || 'fa fa-th-large') } +
                    content_tag(:span, item[:display_name] || @policy_model&.formatted_name.pluralize)
                end
              end
            end
          end
        end.join.html_safe
      end

      # Helper Methods
      def should_display_item?(sidebar_item)
        return true if sidebar_item[:children]&.any? { |sub_item| should_display_item?(sub_item) }
        return validate_cm_path_policy(sidebar_item[:path]) if sidebar_item[:path]&.start_with?('cm_') && (sidebar_item[:display_if].nil? || sidebar_item[:display_if]&.call(current_user))
        return true if sidebar_item[:display_if]&.call(current_user) || sidebar_item[:display_if].nil? && sidebar_item[:children].nil?

        false
      end

      def collapse_path(main_item)
        {
          'data-bs-toggle' => 'collapse',
          'href' => "##{(main_item[:display_name] || @policy_model&.display_name).parameterize}Collapse",
          'role' => 'button',
          'aria-expanded' => 'true',
          'aria-controls' => "#{(main_item[:display_name] || @policy_model&.display_name).parameterize}Collapse",
          'data-cm-nav-id' => "##{(main_item[:display_name] || @policy_model&.display_name).parameterize}Collapse"
        }
      end

      def generate_sub_menu(sidebar_item)
        return ''.html_safe unless sidebar_item[:children].present?

        sub_menu = sidebar_item[:children].filter_map { |sub_item| sub_menu_link(sub_item) }.join.html_safe
        sub_menu_state_class = sidebar_item[:children].any? { |sub_item| 
        recognized_path = sub_item[:path].present? && sub_item[:path].start_with?('cm_') ? cm_recognize_path(sub_item[:path]) : {}
        get_route(sub_item[:path]).present? && request.params.dig(:tab_id) == ((recognized_path[:controller].to_s + '#' + recognized_path[:action].to_s).gsub("/", "_").gsub("#", "_")) } ? 'show' : 'collapse'
        content_tag(:div, id: "#{(sidebar_item[:display_name] || @policy_model&.formatted_name.pluralize).parameterize}Collapse", "data-cm-nav-id": "#{(sidebar_item[:display_name] || @policy_model&.formatted_name.pluralize).parameterize}Collapse", class: sub_menu_state_class) do
          sub_menu
        end
      end

      def sub_menu_link(sub_item)
        return unless should_display_item?(sub_item)

        recognized_path = sub_item[:path].present? && sub_item[:path].start_with?('cm_') ? cm_recognize_path(sub_item[:path]) : {}
        current_path = get_route(sub_item[:path]).present? && request.params.dig(:tab_id) == ((recognized_path[:controller].to_s + '#' + recognized_path[:action].to_s).gsub("/", "_").gsub("#", "_")) ? 'selected-item' : ''

        content_tag(:a, href: get_route(sub_item[:path], sub_item[:query])) do
          content_tag(:div, class: "menu-item submenu-item #{current_path}") do
            content_tag(:span, class: 'menu-icon') { tag.i(class: sub_item[:icon_name] || @policy_model&.icon_name || 'fa fa-th-large') } +
              content_tag(:span, sub_item[:display_name] || @policy_model&.formatted_name.pluralize, {
                  class: 'menu-name',
                  title: sub_item[:display_name] || @policy_model&.formatted_name.pluralize
                }
              )
          end
        end
      end

      def get_route(path, query = nil)
        return '' unless path.present?

        recognized_path = path.start_with?('cm_') ? cm_recognize_path(path) : {}
        base_url = if path.start_with?('cm_')
                     cm_admin.send(path.to_sym) + "?tab_id=#{(recognized_path[:controller].to_s + '#' + recognized_path[:action].to_s).gsub("/", "_").gsub("#", "_")}"
                   elsif Rails.application.routes.url_helpers.method_defined?(path.to_sym)
                     send(path.to_sym)
                   else
                     path
                   end

        return base_url unless query.present?

        query_string = build_query_string(query)
        separator = base_url.include?('?') ? '&' : '?'
        "#{base_url}#{separator}#{query_string}"
      end

      def build_query_string(query)
        return '' unless query.is_a?(Hash)

        { filters: query }.to_query
      end
    end
  end
end
