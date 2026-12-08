module Catalyst
  class ApplicationComponent < ViewComponent::Base
    private

    def validate_inclusion!(name, value, allowed)
      return value if allowed.include?(value)

      raise ArgumentError,
        "#{self.class.name}: #{name} must be one of #{allowed.map(&:inspect).join(", ")}, got #{value.inspect}"
    end
  end
end
