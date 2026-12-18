module Catalyst
  module Models
    # The month a calendar view shows, read from a "YYYY-MM" param.
    class CalendarMonth
      PARAM_FORMAT = "%Y-%m".freeze

      attr_reader :first_day

      def self.param(date) = date.strftime(PARAM_FORMAT)

      # The day a "+N more" link opens in the table view, from a "YYYY-MM-DD" param.
      def self.day(param)
        Date.iso8601(param.to_s) if param.present?
      rescue Date::Error
        nil
      end

      def initialize(param = nil)
        @first_day = Date.strptime(param.to_s, PARAM_FORMAT)
      rescue Date::Error
        @first_day = Date.current.beginning_of_month
      end

      # Whole weeks covering the month, so the first and last rows include days from the neighbouring months.
      # Weeks start on Date.beginning_of_week, which apps set with config.beginning_of_week.
      def visible_range
        first_day.beginning_of_week..first_day.end_of_month.end_of_week
      end

      def weeks = visible_range.each_slice(7).to_a

      def include?(date) = date.month == first_day.month && date.year == first_day.year

      def title = first_day.strftime("%B %Y")
    end
  end
end
