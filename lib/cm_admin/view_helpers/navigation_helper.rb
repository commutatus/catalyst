require 'pagy'

module CmAdmin
  module ViewHelpers
    module NavigationHelper
      include Pagy::Frontend

      def navigation_links(navigation_type)
        if CmAdmin.config.sidebar.present?
        quick_links_content(navigation_type, CmAdmin.config.sidebar)
        else
          default_navigation_links(navigation_type)
        end
      end

      private

      def default_navigation_links(navigation_type)
        CmAdmin.config.cm_admin_models.map do |model|
          next unless model.is_visible_on_sidebar

          path = CmAdmin::Engine.mount_path + '/' + model.name.underscore.pluralize
          if policy([:cm_admin, model.name.classify.constantize]).index?
            if navigation_type == 'sidebar'
              content_tag(:a, href: path) do
                content_tag(:div, class: 'menu-item') do
                  content_tag(:span, class: 'menu-icon') do
                    concat tag.i class: "#{model.icon_name}"
                  end +
                      model.model_name.titleize.pluralize
                end
              end
            elsif navigation_type == 'quick_links'
              content_tag(:a, href: path, class: 'visible') do
                content_tag(:div, class: 'result-item') do
                  content_tag(:span) do
                    concat tag.i class: "#{model.icon_name}"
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

      def quick_links_content(navigation_type, sidebar = [])
        sidebar.filter_map do |main_item|
          path = main_item[:path].to_s
          model_class = constantize_path(path) unless is_url?(path)

          next unless permission_check(main_item[:children]) || is_url?(path) || (model_class && authorized?(model_class, main_item[:policy_name]))

          full_path = if is_url?(path)
                        path
                      else
                        main_item[:children].present? ? nil : "#{CmAdmin::Engine.mount_path}/#{path}"
                      end
          build_navigation_item(navigation_type, main_item, full_path)
        end.join.html_safe
      end

      def build_navigation_item(navigation_type, item, path)
        if navigation_type == 'sidebar'
          content_tag(:a, href: path) do
            content_tag(:div, class: 'menu-item') do
              content_tag(:span, class: 'menu-icon') do
                tag.i(class: item[:icon_name] || 'fas fa-cogs')
              end +
                item[:display_name] +
                generate_sub_menu(item)
            end
          end
        elsif navigation_type == 'quick_links'
          build_quick_link(item, path)
        end
      end

      def generate_sub_menu(sidebar_item)
        return ''.html_safe unless sidebar_item[:children].present?

        sub_menu = sidebar_item[:children].filter_map { |sub_item| sub_menu_link(sub_item) }.join.html_safe
        content_tag(:span, '', class: 'ms-2') +
          tag.i(class: 'fa fa-chevron-down') +
          content_tag(:div, sub_menu, class: 'menu-sub-list')
      end

      def sub_menu_link(sub_item)
        path = sub_item[:path].to_s
        return unless is_url?(path) || (model_class = constantize_path(path)) && authorized?(model_class, sub_item[:policy_name])

        full_path = is_url?(path) ? path : "#{CmAdmin::Engine.mount_path}/#{path}"

        content_tag(:a, href: full_path) do
          content_tag(:div, class: 'menu-sub-item') do
            content_tag(:i, '', class: "sub-menu-icon #{sub_item[:icon_name] || 'fas fa-cogs'}") +
              content_tag(:span, sub_item[:display_name])
          end
        end
      end

      def build_quick_link(item, base_path)
        item[:children].to_a.filter_map do |sub_item|
          path = sub_item[:path].to_s
          model_class = begin
            constantize_path(path)
          rescue StandardError
            nil
          end
          next unless is_url?(path) || (model_class && authorized?(model_class, sub_item[:policy_name]))

          link_path = is_url?(path) ? path : "#{CmAdmin::Engine.mount_path}/#{path}"

          content_tag(:a, href: link_path, class: 'visible') do
            content_tag(:div, class: 'result-item') do
              content_tag(:span) do
                tag.i(class: sub_item[:icon_name] || 'fas fa-cogs')
              end +
                content_tag(:span, sub_item[:display_name])
            end
          end
        end.join.html_safe
      end

      def is_url?(value)
        value.present? && value.match?(%r{\b((http|https)://)?[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+([/?].*)?\b})
      end

      def authorized?(model_class, policy_name)
        policy([:cm_admin, model_class]).send(:"#{policy_name}?")
      end

      def permission_check(children)
        children&.all? do |sub_item|
          path = sub_item[:path].to_s
          is_url?(path) || (model_class = constantize_path(path)) && authorized?(model_class, sub_item[:policy_name])
        end
      end

      def constantize_path(path)
        # Return nil if the path is a URL
        return nil if is_url?(path)

        # Attempt to constantize the path
        path.classify.constantize
      rescue NameError
        nil
      end
    end
  end
end
