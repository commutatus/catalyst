module CmAdmin
  module UI
    module Button
      class Component < CmAdmin::ApplicationComponent
        VARIANTS = %i[cta primary secondary ghost transparent danger link dark].freeze
        TYPES = %i[button submit reset].freeze

        def initialize(label: nil, variant: :primary, icon: nil, href: nil, type: :button, disabled: false, **html_attrs)
          @label = label
          @variant = validate_inclusion!(:variant, variant, VARIANTS)
          @icon = icon
          @href = href
          @type = validate_inclusion!(:type, type, TYPES)
          @disabled = disabled
          @html_attrs = html_attrs
        end

        def tag_name
          @href ? :a : :button
        end

        def text
          content.presence || @label
        end

        def tag_attributes
          @html_attrs.merge(class: class_names("btn-#{@variant}", @html_attrs[:class], disabled: link_disabled?))
            .merge(@href ? link_attributes : button_attributes)
        end

        private

        def link_disabled?
          @href.present? && @disabled
        end

        # Links can't be disabled natively, so a disabled link drops its href and is hidden from keyboard focus.
        def link_attributes
          @disabled ? {"aria-disabled": "true", tabindex: "-1"} : {href: @href}
        end

        def button_attributes
          {type: @type, disabled: @disabled || nil}
        end
      end
    end
  end
end
