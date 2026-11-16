module CmAdmin
  module UI
    module Toast
      class Component < CmAdmin::ApplicationComponent
        TYPES = %i[info success warning danger].freeze
        ICONS = {
          info: "fa fa-circle-info",
          success: "fa fa-circle-check",
          warning: "fa fa-triangle-exclamation",
          danger: "fa fa-exclamation-circle"
        }.freeze
        DEFAULT_DELAY = 8000

        def initialize(title:, body: nil, type: :info, link: nil, link_text: nil, autohide: true, delay: DEFAULT_DELAY, **html_attrs)
          @title = title
          @body = body
          @type = validate_inclusion!(:type, type.to_sym, TYPES)
          @link = link
          @link_text = link_text.presence || "View"
          @autohide = autohide
          @delay = delay
          @html_attrs = html_attrs
        end

        def self.from_notification(notification)
          new(title: notification.title, body: notification.body, type: notification.level,
            link: notification.link, link_text: notification.link_text,
            data: {notification_id: notification.id})
        end

        def wrapper_attributes
          @html_attrs.merge(
            class: class_names("toast", "cm-notification", "cm-notification--#{@type}", "theme-#{@type}", @html_attrs[:class]),
            role: (@type == :danger) ? "alert" : "status",
            aria: {live: (@type == :danger) ? "assertive" : "polite", atomic: true},
            data: {bs_autohide: @autohide, bs_delay: @delay}.merge(@html_attrs[:data].to_h)
          )
        end

        def icon
          ICONS.fetch(@type)
        end
      end
    end
  end
end
