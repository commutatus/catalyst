module Catalyst
  module UI
    module Calendar
      class Component < Catalyst::ApplicationComponent
        Event = Data.define(:title, :url, :starts_on, :ends_on, :badge_class) do
          def initialize(title:, url:, starts_on:, ends_on: nil, badge_class: nil)
            # An end before the start would file the event under an empty range and hide it entirely.
            ends_on = [ends_on || starts_on, starts_on].max
            super(title:, url:, starts_on:, ends_on:, badge_class: badge_class || "ct-badge-gray")
          end

          def spanning? = ends_on > starts_on
        end

        # A spanning event drawn as one bar across the days it covers in a week row.
        Bar = Data.define(:event, :first_day, :last_day, :start_col, :end_col, :lane) do
          def covers?(date) = date.between?(first_day, last_day)

          def continues_before? = event.starts_on < first_day

          def continues_after? = event.ends_on > last_day
        end

        MONTH_PLACEHOLDER = "__MONTH__".freeze
        DAY_PLACEHOLDER = "__DAY__".freeze
        MAX_EVENTS = 500
        VISIBLE_EVENTS_PER_DAY = 3

        # @param month [Catalyst::Models::CalendarMonth] the month to show
        # @param events [Array<Event>] the records to place on the grid; only the first MAX_EVENTS are shown
        # @param month_url [String] a URL with MONTH_PLACEHOLDER where the "YYYY-MM" month goes
        # @param day_url [String] a URL with DAY_PLACEHOLDER where the "YYYY-MM-DD" day goes; a busy day's
        #   "+N more" links to it
        def initialize(month:, events:, month_url:, day_url:)
          @month = month
          @truncated = events.size > MAX_EVENTS
          @events = events.first(MAX_EVENTS)
          @events_by_day = group_by_day(@events)
          @month_url = month_url
          @day_url = day_url
        end

        def url_for_month(date) = @month_url.sub(MONTH_PLACEHOLDER, Catalyst::Models::CalendarMonth.param(date))

        def url_for_day(date) = @day_url.sub(DAY_PLACEHOLDER, date.iso8601)

        def weekday_names = @month.weeks.first.map { |date| date.strftime("%a") }

        def events_on(date) = @events_by_day.fetch(date, [])

        def days_with_events
          @events_by_day.keys.select { |date| @month.include?(date) }.sort.map { |date| [date, @events_by_day[date]] }
        end

        def day_classes(date)
          class_names("ct-calendar__day", "ct-calendar__day--outside": !@month.include?(date),
            "ct-calendar__day--today": date == Date.current)
        end

        # A day's first few single-day events, then a "+N more" link to that day in the table. Each shown bar
        # covering the day takes one of its visible slots.
        def day_chips(date, events, shown_bars)
          bars_on_day = shown_bars.count { |bar| bar.covers?(date) }
          slots = [VISIBLE_EVENTS_PER_DAY - bars_on_day, 0].max
          links = events.reject(&:spanning?).first(slots).map { |event| event_link(event) }
          hidden = events.size - bars_on_day - links.size
          if hidden.positive?
            links << link_to("+#{hidden} more", url_for_day(date), class: "ct-calendar__more", data: {turbo_frame: "_top"})
          end
          safe_join(links)
        end

        # The phone list shows every event on the days it covers, spanning ones included.
        def agenda_events(date, events)
          links = events.first(VISIBLE_EVENTS_PER_DAY).map { |event| event_link(event) }
          hidden = events.size - VISIBLE_EVENTS_PER_DAY
          if hidden.positive?
            links << link_to("+#{hidden} more", url_for_day(date), class: "ct-calendar__more", data: {turbo_frame: "_top"})
          end
          safe_join(links)
        end

        def bar_link(bar)
          event_tag(bar.event, class: ["ct-calendar__bar", "status-tag", bar.event.badge_class,
            {"ct-calendar__bar--continues-before": bar.continues_before?, "ct-calendar__bar--continues-after": bar.continues_after?}],
            style: "grid-column: #{bar.start_col} / #{bar.end_col + 1}; --lane: #{bar.lane}",
            title: bar.event.title, aria: {label: bar_label(bar)})
        end

        # Screen readers can't see the CSS placement, so each bar names the days it covers.
        def bar_label(bar)
          if bar.first_day == bar.last_day
            "#{bar.event.title}, #{bar.first_day.strftime("%-d %b %Y")}"
          else
            "#{bar.event.title}, #{bar.first_day.strftime("%-d %b")} – #{bar.last_day.strftime("%-d %b %Y")}"
          end
        end

        # Only the first VISIBLE_EVENTS_PER_DAY lanes are drawn, so a crowded week keeps the height of the others.
        def shown_bars(bars) = bars.select { |bar| bar.lane < VISIBLE_EVENTS_PER_DAY }

        def week_style(bars)
          lanes = bars.map(&:lane).max
          "--lanes: #{lanes ? lanes + 1 : 0}"
        end

        def event_link(event)
          event_tag(event, class: ["ct-calendar__event", "status-tag", event.badge_class], title: event.title)
        end

        def event_tag(event, **options)
          return tag.span(event.title, **options) if event.url.blank?

          link_to(event.title, event.url, **options, data: {turbo_frame: "_top"})
        end

        def nav_button(label:, date:, icon: nil, text: nil, variant: :ghost, disabled: false)
          render Catalyst::UI::Button::Component.new(variant:, icon:, label: text, href: url_for_month(date),
            disabled:, title: label, aria: {label:}, data: {turbo_action: "advance", bs_toggle: "tooltip"})
        end

        private

        # Each event is filed under every visible day it covers, so drawing a day is a hash lookup.
        def group_by_day(events)
          visible = @month.visible_range
          events.each_with_object(Hash.new { |hash, date| hash[date] = [] }) do |event, by_day|
            ([event.starts_on, visible.first].max..[event.ends_on, visible.last].min).each { |date| by_day[date] << event }
          end
        end

        # Spanning events overlapping the week, clipped to it and stacked into lanes so overlapping
        # events never share a row. A multi-week event gets one bar per week row. Bars are placed in start order
        # (which keeps the lanes few), and the longer of two starting the same day takes the higher lane.
        def week_bars(week)
          @events.select { |event| event.spanning? && event.starts_on <= week.last && event.ends_on >= week.first }
            .sort_by { |event| [[event.starts_on, week.first].max, -event.ends_on.jd, event.title] }
            .each_with_object([]) do |event, bars|
              first_day = [event.starts_on, week.first].max
              last_day = [event.ends_on, week.last].min
              start_col = (first_day - week.first).to_i + 1
              end_col = (last_day - week.first).to_i + 1
              lane = (0..).find do |number|
                bars.none? { |bar| bar.lane == number && bar.start_col <= end_col && bar.end_col >= start_col }
              end
              bars << Bar.new(event:, first_day:, last_day:, start_col:, end_col:, lane:)
            end
        end
      end
    end
  end
end
