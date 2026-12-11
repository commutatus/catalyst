module Catalyst
  module UI
    module OnboardingEntry
      # Wraps a sidebar link (the block) with its feature's announcement popover.
      class Component < Catalyst::ApplicationComponent
        def initialize(definition:, announced: false)
          @definition = definition
          @announced = announced
        end

        def data
          {
            "controller" => "onboarding-announcement",
            "action" => "click@document->onboarding-announcement#closeOnOutsideClick",
            "onboarding-announcement-key-value" => @definition.key,
            "onboarding-announcement-announced-value" => @announced.to_s
          }
        end
      end
    end
  end
end
