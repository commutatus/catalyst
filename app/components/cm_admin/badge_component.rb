# frozen_string_literal: true

module CmAdmin
  class BadgeComponent < ViewComponent::Base
    STYLES = {
      brand: "bg-brand-softer text-fg-brand-strong",
      alternative: "bg-neutral-primary-soft text-heading",
      gray: "bg-neutral-secondary-medium text-heading",
      danger: "bg-danger-soft text-fg-danger-strong",
      success: "bg-success-soft text-fg-success-strong",
      warning: "bg-warning-soft text-fg-warning"
    }.freeze

    SIZES = {
      default: "text-xs px-1.5 py-0.5",
      lg: "text-sm px-2 py-1"
    }.freeze

    BORDER_CLASSES = {
      brand: "border border-brand-subtle",
      alternative: "border border-default",
      gray: "border border-default-medium",
      danger: "border border-danger-subtle",
      success: "border border-success-subtle",
      warning: "border border-warning-subtle"
    }.freeze

    ROUNDED_CLASSES = {
      default: "rounded",
      full: "rounded-full",
      none: "rounded-none"
    }.freeze

    def initialize(style: :brand, size: :default, bordered: true, href: nil, rounded: :default, class: nil, **options)
      super()
      @style = style
      @size = size
      @bordered = bordered
      @href = href
      @rounded = rounded
      @class = Array.wrap(binding.local_variable_get(:class))
      @options = options
    end

    private

    def classes
      [
        STYLES.fetch(@style),
        SIZES.fetch(@size),
        "font-medium",
        ROUNDED_CLASSES.fetch(@rounded),
        (BORDER_CLASSES.fetch(@style) if @bordered),
        @class
      ].compact.join(" ")
    end

    def tag_name
      @href.present? ? :a : :span
    end

    def tag_options
      opts = { class: classes }
      opts[:href] = @href if @href.present?
      opts.merge(@options)
    end
  end
end
