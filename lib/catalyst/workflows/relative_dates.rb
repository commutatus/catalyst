module Catalyst
  module Workflows
    # Date filters are stored as presets and resolved when the workflow runs, so "published last week" still means last
    # week on every Thursday rather than the week the workflow was created.
    module RelativeDates
      PRESETS = %w[today yesterday last_7_days last_30_days this_week last_week this_month last_month].freeze

      module_function

      def filter_value(preset, now)
        from, to = range(preset, now.to_date)
        "#{from.iso8601} to #{to.iso8601}"
      end

      def range(preset, today)
        case preset.to_s
        when "today" then [today, today]
        when "yesterday" then [today - 1, today - 1]
        when "last_7_days" then [today - 6, today]
        when "last_30_days" then [today - 29, today]
        when "this_week" then [today.beginning_of_week, today]
        when "last_week" then [today.prev_week.beginning_of_week, today.prev_week.end_of_week]
        when "this_month" then [today.beginning_of_month, today]
        when "last_month" then [today.prev_month.beginning_of_month, today.prev_month.end_of_month]
        else raise ArgumentError, "unknown date preset #{preset}"
        end
      end
    end
  end
end
