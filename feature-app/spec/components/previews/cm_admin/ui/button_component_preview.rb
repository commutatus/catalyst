module CmAdmin
  module Ui
    class ButtonComponentPreview < ViewComponent::Preview
      # @param label text
      # @param variant select { choices: [cta, primary, secondary, ghost, transparent, danger, link, dark] }
      # @param icon text
      # @param disabled toggle
      def playground(label: "Save changes", variant: :cta, icon: "fa fa-check", disabled: false)
        render ButtonComponent.new(label:, variant: variant.to_sym, icon: icon.presence, disabled:)
      end

      def variants
        render_with_template(locals: {variants: ButtonComponent::VARIANTS})
      end

      def as_link
        render ButtonComponent.new(label: "Open docs", variant: :secondary, href: "https://docs.cm-admin.commutatus.com/docs")
      end

      def disabled_link
        render ButtonComponent.new(label: "Open docs", variant: :secondary, href: "#", disabled: true)
      end
    end
  end
end
