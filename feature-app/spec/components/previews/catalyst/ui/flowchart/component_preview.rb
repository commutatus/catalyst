module Catalyst
  module UI
    module Flowchart
      class ComponentPreview < ViewComponent::Preview
        STEPS = [
          {title: "Every day at 09:00", subtitle: "Runs automatically", icon: "clock", tone: :warning, shape: :pill},
          {title: "Billing invoices", subtitle: "Gets the list", icon: "database", tone: :info},
          {title: "Narrowed to", subtitle: ["Status: overdue", "Newest first"], icon: "filter"},
          {title: "Emails an Excel file", subtitle: "To the query owner", icon: "file-excel", tone: :success}
        ].freeze

        # A chain of steps, each with an icon, a tone and an optional pill shape.
        #
        # @param direction select { choices: [LR, TD] }
        # @param animated toggle
        def default(direction: "LR", animated: true)
          render Catalyst::UI::Flowchart::Component.new(steps: STEPS, direction:, animated:)
        end

        # Every tone side by side.
        def tones
          steps = Catalyst::UI::Flowchart::Component::TONES.keys.map { |tone| {title: tone.to_s.humanize, subtitle: ":#{tone}", tone:} }
          render Catalyst::UI::Flowchart::Component.new(steps:, animated: false)
        end

        # Raw Mermaid, e.g. written by Catalyst AI, led by a step.
        def with_source
          render Catalyst::UI::Flowchart::Component.new(
            steps: [STEPS.first],
            source: "flowchart LR\nA[Lists newest users] --> B{Any new?}\nB -->|Yes| C[Emails the list]\nB -->|No| D[Does nothing]"
          )
        end
      end
    end
  end
end
