module Catalyst
  module UI
    module Button
      class ComponentPreview < ViewComponent::Preview
        # @param label text
        # @param variant select { choices: [cta, primary, secondary, ghost, transparent, danger, link, dark] }
        # @param icon text
        # @param disabled toggle
        # @param loading toggle
        # @param loading_text text
        def playground(label: "Save changes", variant: :cta, icon: "fa fa-check", disabled: false, loading: false, loading_text: "Submitting...")
          render Component.new(label:, variant: variant.to_sym, icon: icon.presence, disabled:, loading:, loading_text: loading_text.presence)
        end

        def loading
          render Component.new(label: "Save changes", variant: :cta, loading: true, loading_text: "Submitting...")
        end

        def variants
          render_with_template(locals: {variants: Component::VARIANTS})
        end

        def as_link
          render Component.new(label: "Open docs", variant: :secondary, href: "https://docs.catalyst.betterplatforms.net/docs")
        end

        def disabled_link
          render Component.new(label: "Open docs", variant: :secondary, href: "#", disabled: true)
        end
      end
    end
  end
end
