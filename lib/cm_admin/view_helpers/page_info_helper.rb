module CmAdmin
  module ViewHelpers
    module PageInfoHelper
      def page_title
        @action.title || @model.title || "#{@model.ar_model.name} | #{@action.name&.titleize} | Admin"
      end

      def action_title
        show_action = CmAdmin::Models::Action.find_by(@model, name: 'show')
        title = @current_action.page_title.presence
        begin
          if @action.present? && title.present? && @ar_object.present?
            title.instance_of?(Symbol) ? @ar_object.send(title) : title
          elsif show_action.page_title.present? &&
                (%i[custom tab].include?(@action&.action_type) ||
                 %i[form_modal form_page].include?(@action&.display_type) ||
                 %i[history].include?(@action&.name&.to_sym))
            @ar_object.send(show_action.page_title)
          else
            case action_name
            when 'index'
              @model.formatted_name.pluralize
            when 'new'
              "Add #{@model.formatted_name}"
            when 'edit'
              "Edit #{@model.formatted_name}"
            else
              display_name(@ar_object)
            end
          end
        rescue StandardError => e
          capture_field_error(e, @ar_object, @current_action.page_title)
        end
      end

      def page_description_content
        sanitize(@current_action.page_description.to_s, tags: %w[p ul ol li strong em b i u s a br span], attributes: %w[href])
          .gsub('<a ', '<a target="_blank" rel="noopener" ')
      end

      def title_icon
        config = @current_action.title_icon
        return unless config.is_a?(Hash) && config[:icon_name].present? && config[:url].present?
        return if config[:display_if].respond_to?(:call) && !config[:display_if].call(@ar_object)

        html_options = { class: 'entity-header__icon-btn', target: '_blank', rel: 'noopener' }
        html_options[:data] = { bs_toggle: 'tooltip', bs_placement: 'top', bs_title: config[:tooltip] } if config[:tooltip].present?
        link_to config[:url], html_options do
          tag.i(class: config[:icon_name])
        end
      end

      def page_url(action_name = @action.name, ar_object = nil)
        base_path = "#{CmAdmin::Engine.mount_path}/#{@model.name.downcase.pluralize}"
        case action_name
        when 'index'
          base_path
        when 'new'
          "#{base_path}/new"
        when 'edit'
          "#{base_path}/#{ar_object.id}/edit"
        when 'destroy'
          "#{base_path}/#{ar_object.id}"
        end
      end

      def custom_action_items(custom_action, current_action_name)
        return unless display_action?(action: custom_action)

        case custom_action.display_type
        when :icon_only
          custom_action_icon(custom_action, current_action_name)
        when :button
          custom_action_button(custom_action, current_action_name)
        when :modal, :form_modal
          custom_modal_button(custom_action)
        when :link
          path = custom_action.redirect_to.call(@ar_object)
          link_to path, class: 'btn-secondary ms-2', target: '_blank' do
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
        button_to cm_admin.send("cm_#{custom_action.name}_#{@model.name.underscore}_path"), method: :post, params: { selected_ids: '' } do
          content_tag(:span) do
            if custom_action.icon_style.present?
              content_tag(:i, '', class: custom_action.icon_name, style: custom_action.icon_style)
            else
              content_tag(:i, '', class: custom_action.icon_name)
            end
          end
        end
      end

      def custom_action_button(custom_action, current_action_name)
        if current_action_name == 'index'
          button_to custom_action_title(custom_action),
                    "#{@model.name.underscore.pluralize}/#{custom_action.path || custom_action.name}", class: 'btn-secondary ms-2', method: custom_action.verb
        elsif current_action_name == "show"
          button_to custom_action.path.gsub(':id', params[:id]), class: 'btn-secondary ms-2', method: custom_action.verb do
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
        link_to '', class: 'btn-secondary ms-2', data: { bs_toggle: "modal", bs_target: "##{custom_action.name.classify}Modal-#{@ar_object.id}" } do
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
        path = cm_admin.send("cm_#{custom_action.name}_#{@model.name.underscore}_path", @ar_object.id, custom_action.url_params)
        link_to path, class: 'btn-secondary ms-2', method: :get, target: '_blank' do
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
        content_tag :div, class: 'bulk-action-dropdown' do
          concat(link_to('Bulk Actions', '#', class: 'dropdown-toggle', role: 'button', id: 'dropdownMenuLink', data: { bs_toggle: 'dropdown' },
                                              aria: { expanded: false }))

          concat(
            content_tag(:ul, class: 'dropdown-menu', aria: { labelledby: 'dropdownMenuLink' }) do
              bulk_action_dropdown_items(bulk_items, current_action_name)
            end
          )
        end
      end

      def bulk_action_dropdown_items(bulk_items, current_action_name)
        model_name = @associated_model&.name.presence || @model.name

        bulk_items.each do |bulk_action|
          next unless bulk_action.name.present? && policy([:cm_admin, model_name.classify.constantize]).send(:"#{bulk_action.name}?")

          scoped_model = bulk_action.name.present? && policy([:cm_admin, model_name.classify.constantize]).send(:"#{bulk_action.name}?")

          has_scoped_record = if current_action_name == 'index'
                                scoped_model.present?
                              else
                                scoped_model.find_by(id: ar_object.id).present?
                              end

          next unless bulk_action.display_if.call(@ar_object) && has_scoped_record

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

      def bulk_action_button(bulk_action)
        model_name = @associated_model.present? ? @associated_model.name : @model.name
        concat(content_tag(:li, class: 'bulk-action-item', data: { action: bulk_action.name }) do
          button_to cm_admin.send("cm_#{bulk_action.name}_#{model_name.underscore}_path"), method: :post,
                                                                                           params: { selected_ids: '', associated_model_name: @associated_model&.name,
                                                                                                     aar_object_id: @ar_object&.id }, class: 'bulk-action-button dropdown-item' do
            concat(content_tag(:div, class: 'bulk-action-icon') do
              if bulk_action.icon_style.present?
                concat(content_tag(:i, '', class: bulk_action.icon_name, style: bulk_action.icon_style))
              else
                concat(content_tag(:i, '', class: bulk_action.icon_name))
              end
            end)
            concat(content_tag(:span, I18n.t(custom_action_title(bulk_action), default: custom_action_title(bulk_action))))
          end
        end)
      end

      def bulk_action_modal(bulk_action)
        concat(content_tag(:li, class: 'bulk-action-item', data: { action: bulk_action.name }) do
          link_to '#', data: { bs_toggle: 'modal', bs_target: "##{bulk_action.name.classify}Modal-#{@ar_object.id}" }, class: 'dropdown-item' do
            concat(content_tag(:div, class: 'bulk-action-icon') do
              if bulk_action.icon_style.present?
                concat(content_tag(:i, '', class: bulk_action.icon_name, style: bulk_action.icon_style))
              else
                concat(content_tag(:i, '', class: bulk_action.icon_name))
              end
            end)
            concat(content_tag(:span, I18n.t(bulk_action.display_name, default: bulk_action.display_name)))
          end
        end)
      end

      def bulk_action_page(bulk_action)
        concat(content_tag(:li, class: 'bulk-action-item', data: { action: bulk_action.name }) do
          link_to cm_admin.send("cm_#{bulk_action.name}_#{@model.name.underscore}_path", @ar_object, bulk_action.url_params),
                  class: 'dropdown-item' do
            concat(content_tag(:div, class: 'bulk-action-icon') do
              if bulk_action.icon_style.present?
                concat(content_tag(:i, '', class: bulk_action.icon_name, style: bulk_action.icon_style))
              else
                concat(content_tag(:i, '', class: bulk_action.icon_name))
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

      def user_full_name
        return false unless current_user

        return current_user.full_name if defined?(current_user.full_name)

        current_user.email.split('@').first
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
