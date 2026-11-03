module CmAdmin
  class ApplicationComponent < ViewComponent::Base
    private

    # Raise on unsupported options so a typo fails loudly in development and specs,
    # instead of silently rendering the wrong markup.
    def validate_inclusion!(name, value, allowed)
      return value if allowed.include?(value)

      raise ArgumentError,
        "#{self.class.name}: #{name} must be one of #{allowed.map(&:inspect).join(", ")}, got #{value.inspect}"
    end
  end
end
