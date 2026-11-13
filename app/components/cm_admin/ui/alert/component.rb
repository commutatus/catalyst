module CmAdmin
  module UI
    module Alert
      class Component < CmAdmin::ApplicationComponent
        TYPES = %i[primary secondary accent success danger warning info inverse].freeze
        LEGACY_TYPES = {light: :secondary, dark: :inverse}.freeze
        DEFAULT_ICONS = {
          success: "fa fa-circle-check",
          warning: "fa fa-triangle-exclamation",
          danger: "fa fa-exclamation-circle"
        }.freeze
        FALLBACK_ICON = "fa fa-circle-info"

        def initialize(header: nil, body: nil, type: :info, icon: nil, wrapper: true, **html_attrs)
          @header = header
          @body = body
          @type = validate_inclusion!(:type, LEGACY_TYPES.fetch(type.to_sym, type.to_sym), TYPES)
          @icon = icon.presence || DEFAULT_ICONS.fetch(@type, FALLBACK_ICON)
          @wrapper = wrapper
          @html_attrs = html_attrs
        end

        def self.from_model(alert, icon: nil, wrapper: true)
          new(header: alert.header, body: alert.body, type: alert.type, icon: icon || alert.icon_name, wrapper:,
            **alert.html_attrs.to_h.symbolize_keys)
        end

        # The alert template prints header and body as HTML, so the notification's plain text is escaped here.
        def self.from_notification(notification)
          helpers = ActionController::Base.helpers
          link = helpers.link_to(notification.link_text.presence || "View", notification.link, class: "alert-link") if notification.link.present?
          new(header: ERB::Util.html_escape(notification.title), body: helpers.safe_join([notification.body, link].compact, " "),
            type: notification.level, role: "alert", data: {notification_id: notification.id})
        end

        def wrapper_attributes
          @html_attrs.merge(class: class_names("alert", "theme-#{@type}", @html_attrs[:class]))
        end

        def body_html
          content.presence || @body.to_s.html_safe
        end
      end
    end
  end
end
