module Catalyst
  module UI
    module OnboardingEntry
      class ComponentPreview < ViewComponent::Preview
        # The popover starts hidden; the onboarding-announcement controller opens it.
        def default
          definition = Catalyst::Onboarding::Definition.new(:saved_views, {"title" => "Introducing Saved Views",
            "description" => "Save filters and columns, then reuse them anytime.", "path" => "/catalyst/demo_forms",
            "steps" => [{"title" => "Open views", "target" => ".column-btn"}]})
          render(Component.new(definition:)) { "Demo Forms" }
        end
      end
    end
  end
end
