module Catalyst
  module ViewHelpers
    module CalendarHelper
      def calendar_events(records, calendar)
        records.filter_map do |record|
          starts_on = record.public_send(calendar[:date_field])&.to_date
          next unless starts_on

          Catalyst::UI::Calendar::Component::Event.new(
            title: (calendar[:title] ? record.public_send(calendar[:title]) : "##{record.id}").to_s,
            url: ct_path(:show, record, record),
            starts_on:,
            ends_on: calendar[:end_field] && record.public_send(calendar[:end_field])&.to_date,
            badge_class: calendar[:color_by] && (calendar[:badge_class] || {})[record.public_send(calendar[:color_by])]
          )
        end
      end

      # The current index URL, keeping its filters, with the month left as a placeholder for the calendar to fill.
      def calendar_month_url
        index_url_with("view_type" => "calendar", "month" => Catalyst::UI::Calendar::Component::MONTH_PLACEHOLDER)
      end

      # The table view of one day, keeping the filters, with the day left as a placeholder for "+N more" to fill.
      # The displayed month rides along so "Back to calendar" returns to the grid the user left, even when the
      # day cell belongs to a neighbouring month.
      def calendar_day_url
        index_url_with("calendar_day" => Catalyst::UI::Calendar::Component::DAY_PLACEHOLDER,
          "month" => displayed_calendar_month) do |query|
          query.except("view_type", "page")
        end
      end

      # The day the table is narrowed to by a calendar's "+N more" link, if any.
      def calendar_day
        Catalyst::Models::CalendarMonth.day(params[:calendar_day]) if @current_action&.calendar?
      end

      def calendar_day_back_url(day)
        index_url_with("view_type" => "calendar",
          "month" => params[:month].presence || Catalyst::Models::CalendarMonth.param(day)) do |query|
          query.except("calendar_day", "page")
        end
      end

      private

      # The month the calendar grid showed: the month param on the calendar view, falling back to the current
      # month.
      def displayed_calendar_month
        params[:month].presence || Catalyst::Models::CalendarMonth.param(Date.current)
      end

      private

      def index_url_with(changes)
        query = request.query_parameters
        query = yield(query) if block_given?
        "#{request.path}?#{query.merge(changes).to_query}"
      end
    end
  end
end
