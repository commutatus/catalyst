module CmAdmin
  module UI
    module Alert
      class Component < CmAdmin::ApplicationComponent
        TYPES = %i[primary secondary accent success danger warning info inverse].freeze
        # Bootstrap 6 has no light or dark theme; map them so alerts defined for Bootstrap 5 keep rendering.
        LEGACY_TYPES = {light: :secondary, dark: :inverse}.freeze
        DEFAULT_ICONS = {
          success: "fa fa-circle-check",
          warning: "fa fa-triangle-exclamation",
          danger: "fa fa-exclamation-circle"
        }.freeze
        FALLBACK_ICON = "fa fa-circle-info"

        # header and body are rendered as raw HTML because the `alert` DSL accepts HTML strings.
        # wrapper: false renders only the banner body, for callers (such as flash toasts) that supply their own container.
        def initialize(header:, body: nil, type: :info, icon: nil, wrapper: true, **html_attrs)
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
