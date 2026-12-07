module Catalyst
  module UI
    module Calendar
      class Component < Catalyst::ApplicationComponent
        Event = Data.define(:title, :url, :starts_on, :ends_on, :badge_class) do
          def initialize(title:, url:, starts_on:, ends_on: nil, badge_class: nil)
            super(title:, url:, starts_on:, ends_on: ends_on || starts_on, badge_class: badge_class || "ct-badge-gray")
          end
        end

        MONTH_PLACEHOLDER = "__MONTH__".freeze
        DAY_PLACEHOLDER = "__DAY__".freeze
        MAX_EVENTS = 500
        VISIBLE_EVENTS_PER_DAY = 3
        YEARS_AROUND_TODAY = 10

        # @param month [Catalyst::Models::CalendarMonth] the month to show
        # @param events [Array<Event>] the records to place on the grid; only the first MAX_EVENTS are shown
        # @param month_url [String] a URL with MONTH_PLACEHOLDER where the "YYYY-MM" month goes
        # @param day_url [String] a URL with DAY_PLACEHOLDER where the "YYYY-MM-DD" day goes; a busy day's
        #   "+N more" links to it
        def initialize(month:, events:, month_url:, day_url:)
          @month = month
          @truncated = events.size > MAX_EVENTS
          @events_by_day = group_by_day(events.first(MAX_EVENTS))
          @month_url = month_url
          @day_url = day_url
        end

        def url_for_month(date) = @month_url.sub(MONTH_PLACEHOLDER, Catalyst::Models::CalendarMonth.param(date))

        def url_for_day(date) = @day_url.sub(DAY_PLACEHOLDER, date.iso8601)

        def month_options = (1..12).map { |number| [Date::MONTHNAMES[number], format("%02d", number)] }

        def year_options
          years = (Date.current.year - YEARS_AROUND_TODAY)..(Date.current.year + YEARS_AROUND_TODAY)
          (years.to_a | [@month.first_day.year]).sort
        end

        def weekday_names = @month.weeks.first.map { |date| date.strftime("%a") }

        def events_on(date) = @events_by_day.fetch(date, [])

        def days_with_events
          @events_by_day.keys.select { |date| @month.include?(date) }.sort.map { |date| [date, @events_by_day[date]] }
        end

        def day_classes(date)
          class_names("ct-calendar__day", "ct-calendar__day--outside": !@month.include?(date),
            "ct-calendar__day--today": date == Date.current)
        end

        # A day's first few events, then a "+N more" link to that day in the table. Used by the grid and the phone list,
        # so neither draws more than VISIBLE_EVENTS_PER_DAY chips for a day.
        def day_events(date, events)
          links = events.first(VISIBLE_EVENTS_PER_DAY).map { |event| event_link(event) }
          hidden = events.size - VISIBLE_EVENTS_PER_DAY
          if hidden.positive?
            links << link_to("+#{hidden} more", url_for_day(date), class: "ct-calendar__more", data: {turbo_frame: "_top"})
          end
          safe_join(links)
        end

        def event_link(event)
          link_to(event.title, event.url, class: ["ct-calendar__event", "status-tag", event.badge_class],
            title: event.title, data: {turbo_frame: "_top"})
        end

        def nav_button(label:, date:, icon: nil, text: nil, variant: :ghost, disabled: false)
          render Catalyst::UI::Button::Component.new(variant:, icon:, label: text, href: url_for_month(date),
            disabled:, title: label, aria: {label:}, data: {turbo_action: "advance", bs_toggle: "tooltip"})
        end

        def picker(label:, options:, value:, target:)
          render Catalyst::UI::Select::Component.new(options:, value:, placeholder: label, clearable: false,
            aria: {label:}, data: {calendar_target: target, action: "change->calendar#jump"})
        end

        private

        # Each event is filed under every visible day it covers, so drawing a day is a hash lookup.
        def group_by_day(events)
          visible = @month.visible_range
          events.each_with_object(Hash.new { |hash, date| hash[date] = [] }) do |event, by_day|
            ([event.starts_on, visible.first].max..[event.ends_on, visible.last].min).each { |date| by_day[date] << event }
          end
        end
      end
    end
  end
end
