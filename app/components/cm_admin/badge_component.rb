# frozen_string_literal: true

module CmAdmin
  class BadgeComponent < ViewComponent::Base
    STYLES = {
      brand: "tw:bg-brand-softer tw:text-fg-brand-strong",
      alternative: "tw:bg-neutral-primary-soft tw:text-heading",
      gray: "tw:bg-neutral-secondary-medium tw:text-heading",
      danger: "tw:bg-danger-soft tw:text-fg-danger-strong",
      success: "tw:bg-success-soft tw:text-fg-success-strong",
      warning: "tw:bg-warning-soft tw:text-fg-warning"
    }.freeze

    SIZES = {
      default: "tw:text-xs tw:px-1.5 tw:py-0.5",
      lg: "tw:text-sm tw:px-2 tw:py-1"
    }.freeze

    BORDER_CLASSES = {
      brand: "tw:border tw:border-brand-subtle",
      alternative: "tw:border tw:border-default",
      gray: "tw:border tw:border-default-medium",
      danger: "tw:border tw:border-danger-subtle",
      success: "tw:border tw:border-success-subtle",
      warning: "tw:border tw:border-warning-subtle"
    }.freeze

    def initialize(style: :brand, size: :default, bordered: false, href: nil, **options)
      super
      @style = style
      @size = size
      @bordered = bordered
      @href = href
      @options = options
    end

    private

    def classes
      [
        STYLES.fetch(@style),
        SIZES.fetch(@size),
        "tw:font-medium tw:rounded",
        (BORDER_CLASSES.fetch(@style) if @bordered)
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
