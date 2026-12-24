module Catalyst
  module ViewHelpers
    module PageInfoHelper
      DEFAULT_DASHBOARD_ICON = "fa-solid fa-chart-pie".freeze

      def page_title
        @action.title || @model.title || "#{@model.ar_model.name} | #{@action.name&.titleize} | Admin"
      end

      def action_title
        show_action = Catalyst::Models::Action.find_by(@model, name: "show")
        title = @current_action.page_title.presence
        begin
          if @action.present? && title.present? && (!title.is_a?(Symbol) || @ar_object.present?)
            title.instance_of?(Symbol) ? @ar_object.send(title) : title
          elsif show_action.page_title.present? &&
              (%i[custom tab].include?(@action&.action_type) ||
               %i[form_modal form_page].include?(@action&.display_type) ||
               %i[history].include?(@action&.name&.to_sym))
            @ar_object.send(show_action.page_title)
          else
            case action_name
            when "index"
              @model.formatted_name.pluralize
            when "new"
              "Add #{@model.formatted_name}"
            when "edit"
              "Edit #{@model.formatted_name}"
            else
              display_name(@ar_object)
            end
          end
        rescue => e
          capture_field_error(e, @ar_object, @current_action.page_title)
        end
      end

      def page_description_content
        sanitize(@current_action.page_description.to_s, tags: %w[p ul ol li strong em b i u s a br span], attributes: %w[href])
          .gsub("<a ", '<a target="_blank" rel="noopener" ')
      end

      def title_icon
        config = @current_action.title_icon
        return unless config.is_a?(Hash) && config[:icon_name].present? && config[:url].present?
        return if config[:display_if].respond_to?(:call) && !config[:display_if].call(@ar_object)

        html_options = {class: "entity-header__icon-btn", target: "_blank", rel: "noopener"}
        html_options[:data] = {bs_toggle: "tooltip", bs_placement: "top", bs_title: config[:tooltip]} if config[:tooltip].present?
        link_to config[:url], html_options do
          tag.i(class: config[:icon_name])
        end
      end

      def page_url(action_name = @action.name, ar_object = nil)
        base_path = "#{Catalyst::Engine.mount_path}/#{@model.route_key}"
        case action_name
        when "index"
          base_path
        when "new"
          "#{base_path}/new"
        when "edit"
          "#{base_path}/#{ar_object.id}/edit"
        when "destroy"
          "#{base_path}/#{ar_object.id}"
        end
      end

      def index_dashboard_actions
        @index_dashboard_actions ||= @model.available_actions.select do |action|
          action.action_type == :dashboard && action.show_on_index &&
            Catalyst::Authorization.allowed?(@model.name, @model.ar_model, action.name) &&
            action.display_if.call(@ar_object)
        end
      end

      def index_dashboard_link(dashboard_action, css_class)
        name = I18n.t(dashboard_action.formatted_name, default: dashboard_action.formatted_name)
        variant = css_class[/\Abtn-(\w+)/, 1]&.to_sym
        render Catalyst::UI::Button::Component.new(
          label: name,
          href: ct_path(dashboard_action.name, @model),
          variant: variant,
          icon: dashboard_action.icon_name.presence || DEFAULT_DASHBOARD_ICON,
          class: variant ? css_class.delete_prefix("btn-#{variant}").strip.presence : css_class
        )
      end

      def custom_action_items(custom_action, current_action_name)
        model_name = @associated_model&.name.presence || @model.name
        return unless Catalyst::Authorization.display_action?(model_name, custom_action, @ar_object)

        case custom_action.display_type
        when :icon_only
          custom_action_icon(custom_action, current_action_name)
        when :button
          custom_action_button(custom_action, current_action_name)
        when :modal, :form_modal
          custom_modal_button(custom_action)
        when :link
          path = custom_action.redirect_to.call(@ar_object)
          render Catalyst::UI::Button::Component.new(href: path, variant: :secondary, class: "ms-3", target: "_blank") do
            concat(content_tag(:span) do
              tag.i class: custom_action.icon_name, style: custom_action.icon_style
            end)
            concat content_tag(:span, custom_action_title(custom_action))
          end
        when :page, :form_page
          custom_page_button(custom_action)
        end
      end

      def custom_action_icon(custom_action, _current_action_name)
        button_to ct_path(custom_action.name, @model), method: :post, params: {selected_ids: ""}, data: {turbo_frame: "_top"} do
          content_tag(:span) do
            if custom_action.icon_style.present?
              content_tag(:i, "", class: custom_action.icon_name, style: custom_action.icon_style)
            else
              content_tag(:i, "", class: custom_action.icon_name)
            end
          end
        end
      end

      def custom_action_button(custom_action, current_action_name)
        if current_action_name == "index"
          button_to custom_action_title(custom_action),
            "#{@model.route_key}/#{custom_action.path || custom_action.name}", class: "btn-secondary ms-3", method: custom_action.verb, data: {turbo_frame: "_top"}
        elsif current_action_name == "show"
          button_to custom_action.path.gsub(":id", params[:id]), class: "btn-secondary ms-3", method: custom_action.verb, data: {turbo_frame: "_top"} do
            concat(content_tag(:span) do
              if custom_action.icon_style.present?
                tag.i class: custom_action.icon_name, style: custom_action.icon_style
              else
                tag.i class: custom_action.icon_name
              end
            end)
            concat content_tag(:span, I18n.t(custom_action_title(custom_action), default: custom_action_title(custom_action)))
          end
        end
      end

      def custom_modal_button(custom_action)
        render Catalyst::UI::Button::Component.new(href: "", variant: :secondary, class: "ms-3", data: {bs_toggle: "dialog", bs_target: "##{custom_action.name.classify}Modal-#{@ar_object.id}"}) do
          concat(content_tag(:span) do
            if custom_action.icon_style.present?
              tag.i class: custom_action.icon_name, style: custom_action.icon_style
            else
              tag.i class: custom_action.icon_name
            end
          end)
          concat content_tag(:span, I18n.t(custom_action_title(custom_action), default: custom_action_title(custom_action)))
        end
      end

      def custom_page_button(custom_action)
        path = ct_path(custom_action.name, @model, @ar_object.id, custom_action.url_params)
        render Catalyst::UI::Button::Component.new(href: path, variant: :secondary, class: "ms-3", target: "_blank") do
          concat(content_tag(:span) do
            if custom_action.icon_style.present?
              tag.i class: custom_action.icon_name, style: custom_action.icon_style
            else
              tag.i class: custom_action.icon_name
            end
          end)
          concat content_tag(:span, I18n.t(custom_action_title(custom_action), default: custom_action_title(custom_action)))
        end
      end

      def bulk_action_items(bulk_items, current_action_name)
        content_tag :div, class: "bulk-action-dropdown" do
          concat(content_tag(:span, "", class: "table-info-separator", aria: {hidden: "true"}))

          concat(
            render(Catalyst::UI::Button::Component.new(href: "#", variant: :ghost, class: "bulk-action-toggle", id: "dropdownMenuLink",
              role: "button", data: {bs_toggle: "menu"}, aria: {expanded: false})) do
              concat(tag.i(class: "fa-regular fa-layer-group"))
              concat(content_tag(:span, "Bulk Actions"))
            end
          )

          concat(
            content_tag(:ul, class: "menu", aria: {labelledby: "dropdownMenuLink"}) do
              bulk_action_dropdown_items(bulk_items, current_action_name)
            end
          )
        end
      end

      def bulk_action_dropdown_items(bulk_items, current_action_name)
        model_name = @associated_model&.name.presence || @model.name

        visible_items = bulk_items.select do |action|
          action.name.present? &&
            Catalyst::Authorization.allowed?(model_name, model_name.constantize, action.name) &&
            action.display_if.call(@ar_object)
        end
        visible_items.group_by(&:group_name).each do |group_name, actions|
          if group_name.present?
            concat(content_tag(:li, class: "menu-header") do
              concat(tag.i(class: "#{actions.first.group_icon_name} me-3", style: actions.first.group_icon_style))
              concat(group_name)
            end)
          end
          actions.each do |bulk_action|
            case bulk_action.display_type
            when :button
              bulk_action_button(bulk_action)
            when :modal, :form_modal
              bulk_action_modal(bulk_action)
            when :page
              bulk_action_page(bulk_action)
            end
          end
        end
      end

      def bulk_action_button(bulk_action)
        model_name = @associated_model.present? ? @associated_model.name : @model.name
        concat(content_tag(:li, class: "bulk-action-item", data: {action: bulk_action.name}) do
          button_to ct_path(bulk_action.name, model_name), method: :post,
            params: {selected_ids: "", associated_model_name: @associated_model&.name, aar_object_id: @ar_object&.id}, class: "bulk-action-button menu-item",
            data: {turbo_frame: "_top"} do
            concat(content_tag(:div, class: "bulk-action-icon") do
              if bulk_action.icon_style.present?
                concat(content_tag(:i, "", class: bulk_action.icon_name, style: bulk_action.icon_style))
              else
                concat(content_tag(:i, "", class: bulk_action.icon_name))
              end
            end)
            concat(content_tag(:span, I18n.t(custom_action_title(bulk_action), default: custom_action_title(bulk_action))))
          end
        end)
      end

      def bulk_action_modal(bulk_action)
        concat(content_tag(:li, class: "bulk-action-item", data: {action: bulk_action.name}) do
          link_to "#", data: {bs_toggle: "dialog", bs_target: "##{bulk_action.name.classify}Modal-#{@ar_object.id}"}, class: "menu-item" do
            concat(content_tag(:div, class: "bulk-action-icon") do
              if bulk_action.icon_style.present?
                concat(content_tag(:i, "", class: bulk_action.icon_name, style: bulk_action.icon_style))
              else
                concat(content_tag(:i, "", class: bulk_action.icon_name))
              end
            end)
            concat(content_tag(:span, I18n.t(bulk_action.display_name, default: bulk_action.display_name)))
          end
        end)
      end

      def bulk_action_page(bulk_action)
        concat(content_tag(:li, class: "bulk-action-item", data: {action: bulk_action.name}) do
          link_to ct_path(bulk_action.name, @model, @ar_object, bulk_action.url_params),
            class: "menu-item" do
            concat(content_tag(:div, class: "bulk-action-icon") do
              if bulk_action.icon_style.present?
                concat(content_tag(:i, "", class: bulk_action.icon_name, style: bulk_action.icon_style))
              else
                concat(content_tag(:i, "", class: bulk_action.icon_name))
              end
            end)
            concat(content_tag(:span, I18n.t(bulk_action.display_name, default: bulk_action.display_name)))
          end
        end)
      end

      def custom_action_title(custom_action)
        custom_action.display_name.to_s.presence || custom_action.name.to_s.titleize
      end

      def tab_display_name(nav_item_name)
        nav_item_name.instance_of?(Symbol) ? nav_item_name.to_s.titleize : nav_item_name.to_s
      end

      def ct_tab_count_badge(nav_item)
        return unless nav_item.action_name.present? && nav_item.show_count

        tab_action = Catalyst::Models::Action.find_by(@model, name: nav_item.action_name)
        association_name = (nav_item.action_name == "comments") ? "comments" : tab_action&.child_records
        return unless association_name.present? && @ar_object.respond_to?(association_name)

        associated_records = @ar_object.send(association_name)
        record_count = if nav_item.has_one?
          associated_records.present? ? 1 : 0
        else
          associated_records = Catalyst::Authorization.policy_scope(@model.name, nav_item.action_name, associated_records)
          tab_action.scopes.each { |scope| associated_records = associated_records.send(scope) }
          number_with_delimiter(associated_records&.count.to_i)
        end
        tag.span(record_count, class: (nav_item.action_name == action_name) ? "active-badge" : "in-active-badge")
      end

      def user_full_name
        return false unless current_user

        return current_user.full_name if defined?(current_user.full_name)

        current_user.email.split("@").first
      end

      def nested_section_title(record, nested_form_field)
        if nested_form_field.header.present?
          record.send(nested_form_field.header)
        else
          nested_form_field.field_name.to_s.titleize
        end
      end
    end
  end
end
