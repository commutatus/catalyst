module Catalyst
  module UI
    module Calendar
      class ComponentPreview < ViewComponent::Preview
        MONTH = Catalyst::Models::CalendarMonth.new("2026-12")

        # A month of leave requests, including one that spans several days and a busy day that folds into "+N more".
        # Narrower than 768px it switches to a list grouped by day.
        def month
          render(Component.new(month: MONTH, events: sample_events, month_url: "#__MONTH__", day_url: "#__DAY__"))
        end

        # A month with nothing scheduled.
        def empty_month
          render(Component.new(month: MONTH, events: [], month_url: "#__MONTH__", day_url: "#__DAY__"))
        end

        private

        def sample_events
          [
            event("Anbu", 1, badge_class: "ct-badge-green"),
            event("Rian", 3, ends_day: 5, badge_class: "ct-badge-yellow"),
            event("Mahaveer", 10, badge_class: "ct-badge-blue"),
            event("Nischal", 10, badge_class: "ct-badge-green"),
            event("Sumukh", 10, badge_class: "ct-badge-red"),
            event("Gurpal", 10, badge_class: "ct-badge-gray"),
            event("Brijesh", 10, badge_class: "ct-badge-green"),
            event("Venky", 24, ends_day: 31, badge_class: "ct-badge-green")
          ]
        end

        def event(title, day, badge_class:, ends_day: day)
          Component::Event.new(title:, url: "#", starts_on: Date.new(2026, 12, day),
            ends_on: Date.new(2026, 12, ends_day), badge_class:)
        end
      end
    end
  end
end
