module Catalyst
  module UI
    module Button
      class Component < Catalyst::ApplicationComponent
        VARIANTS = %i[cta primary secondary ghost transparent danger link dark].freeze
        TYPES = %i[button submit reset].freeze

        def initialize(label: nil, variant: :primary, icon: nil, href: nil, type: :button, disabled: false, loading: false, loading_text: nil, **html_attrs)
          @label = label
          @variant = variant.nil? ? nil : validate_inclusion!(:variant, variant, VARIANTS)
          @icon = icon
          @href = href
          @type = validate_inclusion!(:type, type, TYPES)
          @disabled = disabled
          @loading = loading
          @loading_text = loading_text
          @html_attrs = html_attrs
        end

        def tag_name
          @href ? :a : :button
        end

        def text
          content.presence || @label
        end

        def tag_attributes
          @html_attrs.merge(class: class_names(("btn-#{@variant}" if @variant), @html_attrs[:class], disabled: link_disabled?))
            .merge(@href ? link_attributes : button_attributes)
        end

        private

        def link_disabled?
          @href.present? && @disabled
        end

        def link_attributes
          @disabled ? {"aria-disabled": "true", tabindex: "-1"} : {href: @href}
        end

        def button_attributes
          {type: @type, disabled: @disabled || nil}.merge(loading_attributes)
        end

        # aria-disabled (not the disabled attribute) so a loading button keeps
        # focus and stays in the tab order while submission is in flight.
        def loading_attributes
          @loading ? {"aria-busy": "true", "aria-disabled": "true"} : {}
        end
      end
    end
  end
end
