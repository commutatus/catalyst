require 'pagy'
require 'uri'

module CmAdmin
  module ViewHelpers
    module NavigationHelper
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
        CmAdmin.config.cm_admin_models.map do |model|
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
                  content_tag(:span) do
                    concat tag.i class: model.icon_name.to_s
                  end +
                    content_tag(:span) do
                      model.model_name
                    end
                end
              end
            end
          end
        end.join.html_safe
      end

      def custom_navigation_links(navigation_type, sidebar = [])
        sidebar.filter_map do |main_item|
          path = main_item[:children].present? ? nil : route_exists?(main_item[:path])
          next unless main_item[:display_if].nil? || main_item[:display_if].call(current_user)

          if navigation_type == 'sidebar'
            content_tag(:a, href: path) do
              content_tag(:div, class: 'menu-item') do
                content_tag(:div, class: 'menu-icon') do
                  tag.i(class: main_item[:icon_name] || 'fas fa-cogs')
                end +
                content_tag(:div, class: 'menu-text') do
                  concat content_tag(:span, main_item[:display_name])
                  concat tag.i(class: 'fa fa-chevron-down') if main_item[:children].present?
                end +
                generate_sub_menu(main_item)
              end
            end
          elsif navigation_type == 'quick_links'
            (main_item[:children] || [main_item]).filter_map do |item|
              link_path = route_exists?(item[:path])
              next unless main_item[:display_if].nil? || main_item[:display_if].call(current_user)

              content_tag(:a, href: link_path, class: 'visible') do
                content_tag(:div, class: 'result-item') do
                  content_tag(:span) { tag.i(class: item[:icon_name] || 'fas fa-cogs') } +
                    content_tag(:span, item[:display_name])
                end
              end
            end
          end
        end.join.html_safe
      end

      def generate_sub_menu(sidebar_item)
        return ''.html_safe unless sidebar_item[:children].present?

        sub_menu = sidebar_item[:children].filter_map { |sub_item| sub_menu_link(sub_item) }.join.html_safe
        content_tag(:div, sub_menu, class: 'menu-sub-list')
      end

      def sub_menu_link(sub_item)
        full_path = sub_item[:children].present? ? nil : route_exists?(sub_item[:path])
        return unless sub_item[:display_if].nil? || sub_item[:display_if].call(current_user)

        content_tag(:a, href: full_path) do
          content_tag(:div, class: 'menu-sub-item') do
            content_tag(:i, '', class: "sub-menu-icon #{sub_item[:icon_name] || 'fas fa-cogs'}") +
              content_tag(:span, sub_item[:display_name])
          end
        end
      end

      def route_exists?(path)
        if path.is_a?(String)
          uri = URI.parse(path)
          uri = uri.scheme ? uri : URI.parse("https://#{path}")
          return uri.to_s if uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
        elsif Rails.application.routes.url_helpers.method_defined?("#{path}_path".to_sym)
          send("#{path}_path".to_sym)
        else
          cm_admin.send("#{path}_path".to_sym)
        end
      rescue URI::InvalidURIError
        nil
      end
    end
  end
end