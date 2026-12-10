require "pagy"
require "digest"

module Catalyst
  module ViewHelpers
    module NavigationHelper
      include Pagy::Frontend

      def navigation_links(navigation_type)
        if Catalyst.config.sidebar.present?
          custom_navigation_links(navigation_type, Catalyst.config.sidebar)
        else
          default_navigation_links(navigation_type)
        end
      end

      # The sidebar as data, for pages that lay it out themselves: the same entries, names, icons and
      # permission checks as `navigation_links`. Groups carry their links in `children` and have no path.
      def navigation_entries
        return Catalyst.config.sidebar.filter_map { |item| custom_navigation_entry(item) } if Catalyst.config.sidebar.present?

        Catalyst.config.catalyst_models.filter_map do |model|
          next unless model.visible_on_sidebar && Catalyst::Authorization.allowed?(model.name, model.ar_model, :index)

          {
            title: translate_name(model.formatted_name.pluralize),
            icon: extract_icon_class(model.icon_name),
            path: "#{Catalyst::Engine.mount_path}/#{model.route_key}",
            children: []
          }
        end
      end

      def tutorial_onboardings
        @tutorial_onboardings ||= available_onboardings.values.select do |definition|
          !definition.path.start_with?("ct_") || validate_ct_path_policy(definition.path)
        end
      end

      private

      def custom_navigation_entry(item, group: true)
        @policy_model = nil
        return unless should_display_item?(item)

        # Named before the children are visited: a group without a name takes it from `@policy_model`.
        entry = {title: translate_name(item[:display_name]), icon: extract_icon_class(item[:icon_name])}
        if group && item[:children].present?
          entry.merge(children: item[:children].filter_map { |child| custom_navigation_entry(child, group: false) })
        else
          entry.merge(path: get_route(item[:path], item[:query]), children: [])
        end
      end

      def default_navigation_links(navigation_type)
        Catalyst.config.catalyst_models.map do |model|
          next unless model.visible_on_sidebar

          path = "#{Catalyst::Engine.mount_path}/#{model.route_key}"

          if Catalyst::Authorization.allowed?(model.name, model.ar_model, :index)
            if navigation_type == "sidebar"
              translated_name = translate_name(model.formatted_name.pluralize)
              icon_class = extract_icon_class(model.icon_name)
              current_path_class = (request.path == path) ? "selected-item" : ""
              menu_item_attrs = {class: "menu-item #{current_path_class}"}
              menu_icon_attrs = {
                class: "menu-icon",
                "data-bs-toggle": "tooltip",
                "data-bs-placement": "right",
                "data-bs-offset": "0,14",
                "data-bs-title": translated_name
              }
              with_onboarding(path) do |badge|
                content_tag(:a, href: path) do
                  content_tag(:div, menu_item_attrs) do
                    content_tag(:span, menu_icon_attrs) { tag.i(class: icon_class) } +
                      content_tag(:span, translated_name, class: "menu-name", title: translated_name) +
                      badge + content_tag(:span, "".html_safe, class: "list-arrow")
                  end
                end
              end
            elsif navigation_type == "quick_links"
              content_tag(:a, href: path, class: "visible") do
                content_tag(:div, class: "result-item") do
                  content_tag(:div, class: "result-text") do
                    content_tag(:span, class: "result-icon") do
                      concat tag.i class: model.icon_name.to_s
                    end +
                      content_tag(:span) do
                        translate_name(model.formatted_name.pluralize)
                      end
                  end
                end
              end
            end
          end
        end.join.html_safe
      end

      def custom_navigation_links(navigation_type, sidebar = [])
        sidebar.filter_map do |main_item|
          @policy_model = nil
          next unless should_display_item?(main_item)

          item_id = generate_item_id(main_item[:path], main_item[:query])
          popover_content = generate_sub_menu_content(main_item)
          path = main_item[:children].present? ? collapse_path(main_item, popover_content) : {href: get_route(main_item[:path], main_item[:query])}
          is_parent_active = current_tab_by_id?(item_id, main_item) || current_tab_by_url?(main_item)
          is_child_active = main_item[:children].to_a.any? do |sub_item|
            sub_item_id = generate_item_id(sub_item[:path], sub_item[:query])
            current_tab_by_id?(sub_item_id, sub_item) || current_tab_by_url?(sub_item) || current_path_belongs_to_item?(sub_item)
          end
          current_path_class = (is_parent_active || is_child_active) ? "selected-item" : ""

          if navigation_type == "sidebar"
            translated_name = translate_name(main_item[:display_name])
            icon_class = extract_icon_class(main_item[:icon_name])
            menu_item_attrs = {class: "menu-item #{current_path_class}"}
            menu_icon_attrs = {
              class: "menu-icon",
              "data-bs-toggle": "tooltip",
              "data-bs-placement": "right",
              "data-bs-offset": "0,14",
              "data-bs-title": translated_name
            }

            item_url = get_route(main_item[:path], main_item[:query]) if main_item[:children].blank?
            with_onboarding(item_url) do |badge|
              content_tag(:a, path) do
                content_tag(:div, menu_item_attrs) do
                  content_tag(:span, menu_icon_attrs) { tag.i(class: icon_class) } +
                    content_tag(:span, translated_name, class: "menu-name", title: translated_name) +
                    badge + content_tag(:span, class: "list-arrow") do
                      main_item[:children].present? ? tag.i(class: "sidebar-dropdown-svg fa fa-chevron-down") : "".html_safe
                    end
                end +
                  generate_sub_menu(main_item)
              end
            end
          elsif navigation_type == "quick_links"
            (main_item[:children].presence || [main_item]).filter_map do |item|
              next unless should_display_item?(item)

              content_tag(:a, href: get_route(item[:path], item[:query]), class: "visible") do
                content_tag(:div, class: "result-item") do
                  content_tag(:span) { tag.i(class: extract_icon_class(item[:icon_name])) } +
                    content_tag(:span, item[:display_name].presence || @policy_model&.formatted_name&.pluralize)
                end
              end
            end
          end
        end.join.html_safe
      end

      def should_display_item?(sidebar_item)
        return true if sidebar_item[:children]&.any? { |sub_item| should_display_item?(sub_item) }

        if sidebar_item[:path]&.start_with?("ct_") && (sidebar_item[:display_if].nil? || sidebar_item[:display_if]&.call(current_user))
          return validate_ct_path_policy(sidebar_item[:path])
        end

        return true if sidebar_item[:display_if].nil? && sidebar_item[:children].nil?

        return true if sidebar_item[:display_if]&.call(current_user)

        false
      end

      def collapse_path(main_item, popover_content = nil)
        collapse_id = "#{(main_item[:display_name].presence || @policy_model&.display_name).parameterize}Collapse"
        path = {
          "data-bs-toggle" => "collapse",
          "href" => "##{collapse_id}",
          "role" => "button",
          "aria-expanded" => "true",
          "aria-controls" => collapse_id,
          "data-ct-nav-id" => "##{collapse_id}"
        }

        return path if popover_content.blank?

        path.merge(
          "data-sidebar-has-children" => "true",
          "data-sidebar-popover-content" => popover_content,
          "data-action" => "click->sidebar#toggleCollapsedPopover"
        )
      end

      def generate_sub_menu_content(sidebar_item)
        return nil unless sidebar_item[:children].present?

        content_tag(:div, class: "ct-sidebar-popover-menu") do
          sidebar_item[:children].filter_map { |sub_item| sub_menu_link(sub_item) }.join.html_safe
        end
      end

      def generate_sub_menu(sidebar_item)
        return "".html_safe unless sidebar_item[:children].present?

        sub_menu = sidebar_item[:children].filter_map { |sub_item| sub_menu_link(sub_item) }.join.html_safe
        is_visible = sidebar_item[:children].any? do |sub_item|
          item_id = generate_item_id(sub_item[:path], sub_item[:query])
          current_tab_by_id?(item_id, sub_item) || current_tab_by_url?(sub_item) || current_path_belongs_to_item?(sub_item)
        end
        sub_menu_state_class = is_visible ? "collapse show ct-sidebar-submenu" : "collapse ct-sidebar-submenu"
        sub_menu_div_id = (sidebar_item[:display_name].presence || @policy_model&.formatted_name&.pluralize.to_s).parameterize
        content_tag(:div, id: "#{sub_menu_div_id}Collapse", "data-ct-nav-id": "#{sub_menu_div_id}Collapse", class: sub_menu_state_class) do
          sub_menu
        end
      end

      def sub_menu_link(sub_item)
        return unless should_display_item?(sub_item)

        item_id = generate_item_id(sub_item[:path], sub_item[:query])
        is_active = current_tab_by_id?(item_id, sub_item) || current_tab_by_url?(sub_item)
        current_path_class = is_active ? "selected-item" : ""
        display_name = translate_name(sub_item[:display_name] || @policy_model&.formatted_name&.pluralize)

        item_url = get_route(sub_item[:path], sub_item[:query])
        with_onboarding(item_url) do |badge|
          content_tag(:a, href: item_url) do
            content_tag(:div, class: "menu-item submenu-item #{current_path_class}") do
              content_tag(:span, class: "menu-icon") { tag.i(class: extract_icon_class(sub_item[:icon_name])) } +
                content_tag(:span, display_name, class: "menu-name", title: display_name) + badge
            end
          end
        end
      end

      def get_route(path, query = nil)
        return "" unless path.present?

        base_url = if path.start_with?("ct_")
          catalyst.send(path.to_sym)
        elsif Rails.application.routes.url_helpers.method_defined?(path.to_sym)
          send(path.to_sym)
        else
          path
        end
        return base_url unless query.present?

        processed_query = process_query(query)
        separator = base_url.include?("?") ? "&" : "?"
        "#{base_url}#{separator}#{processed_query.to_query}"
      end

      # Generate a unique identifier for a navigation item based on its path and query parameters
      # Reason for using MD5: It's a fast and simple way to generate a unique identifier for a navigation item based on its path and query parameters
      def generate_item_id(path, query)
        components = [path.to_s]
        if query.present?
          processed_query = process_query(query)
          components << normalize_query(processed_query).to_json
        end
        Digest::MD5.hexdigest(components.join("|"))
      end

      def normalize_query(query)
        # To maintain hash key type, so that both string and symbol keys work and sort the keys
        query&.deep_symbolize_keys&.sort&.to_h
      end

      def process_query(query)
        query.is_a?(Proc) ? query.call : query
      end

      def current_tab_by_id?(item_id, item)
        current_path_id = generate_current_request_id(item[:path])
        item_id == current_path_id
      end

      def generate_current_request_id(item_path)
        return nil unless item_path&.start_with?("ct_")

        item_path_result = catalyst.send(item_path.to_sym)
        return nil unless item_path_result == request.path

        current_query = request.query_parameters.except("page")
        generate_item_id(item_path, current_query.presence)
      end

      # Match sidebar item URL with current browser URL
      def current_tab_by_url?(item)
        return false unless item[:path].present?

        item_url = get_route(item[:path], item[:query])
        item_base_path = item_url.split("?").first

        current_query = request.query_parameters.except("page")
        current_url = current_query.present? ? "#{request.path}?#{current_query.to_query}" : request.path

        return true if item_url == current_url

        return false if item[:query].present?

        return true if item_base_path == request.path

        true if request.path.start_with?("#{item_base_path}/")
      end

      # Check if current path belongs to item (for parent menu expansion)
      def current_path_belongs_to_item?(item)
        return false unless item[:path].present? && item[:path].start_with?("ct_")

        begin
          item_base_path = catalyst.send(item[:path].to_sym)
          request.path.start_with?(item_base_path)
        rescue => e
          Rails.logger.warn("Navigation helper error for #{item[:path]}: #{e.message}")
          false
        end
      end

      # Yields the "New" badge for the link's label, and wraps the link in its announcement popover,
      # while the onboarding for the link's page is still news to this user.
      def with_onboarding(item_url)
        definition = onboarding_to_announce(item_url)
        return yield("".html_safe) unless definition

        announced = onboarding_progresses[definition.key]&.announced_at.present? || false
        render(Catalyst::UI::OnboardingEntry::Component.new(definition:, announced:)) do
          yield onboarding_badge
        end
      end

      def onboarding_to_announce(item_url)
        return if item_url.blank?

        page = item_url.split("?").first
        definition = available_onboardings.each_value.find { |onboarding| onboarding.resolved_path == page }
        definition if definition&.announce_to?(onboarding_progresses[definition.key])
      end

      def onboarding_tour
        definition = available_onboardings[params[:ct_tour].to_s] if params[:ct_tour].present?
        return unless definition

        tag.div(class: "ct-onboarding-tour", hidden: true,
          data: {controller: "onboarding-tour", onboarding_tour_key_value: definition.key, onboarding_tour_steps_value: definition.steps.to_json})
      end

      def onboarding_badge
        tag.div(class: "ct-onboarding-badge",
          data: {action: "click->onboarding-announcement#toggle", onboarding_announcement_target: "badge"}) do
          render(Catalyst::UI::Badge::Component.new(label: "New", color: :purple))
        end
      end

      def available_onboardings
        @available_onboardings ||= (defined?(current_user) && current_user) ? Catalyst::Onboarding.all : {}
      end

      def onboarding_progresses
        @onboarding_progresses ||= Catalyst::OnboardingProgress.where(owner: current_user, key: available_onboardings.keys).index_by(&:key)
      end

      def translate_name(name)
        display_name = name.presence || @policy_model&.formatted_name&.pluralize
        I18n.t(display_name, default: display_name)
      end

      def extract_icon_class(icon_name)
        icon_name.presence || @policy_model&.icon_name || "fa fa-th-large"
      end
    end
  end
end
