# frozen_string_literal: true

module Catalyst
  module Scheduling
    # A five-field cron expression evaluated in a named time zone, so "0 9 * * 4" in Asia/Kolkata stays 9am local time
    # through daylight-saving changes.
    class Schedule
      PRESETS = {
        "@hourly" => "0 * * * *",
        "@daily" => "0 0 * * *",
        "@weekly" => "0 0 * * 0",
        "@monthly" => "0 0 1 * *",
        "@yearly" => "0 0 1 1 *"
      }.freeze
      FREQUENCY_SAMPLE = 6

      attr_reader :cron_string, :time_zone, :min_interval

      def initialize(cron_string, time_zone, min_interval: nil)
        @cron_string = cron_string.to_s.strip
        @time_zone = time_zone.to_s.strip
        @min_interval = min_interval
      end

      def valid? = errors.empty?

      def errors
        @errors ||= [].tap do |list|
          next list << "time zone #{time_zone.inspect} is not recognised" if zone.nil?
          next list << "must be a five-field cron expression such as \"0 9 * * 4\" (minute hour day month weekday) or one of #{PRESETS.keys.to_sentence}" if cron.nil?

          list << "must not run more often than every #{min_interval.inspect}" if min_interval && too_frequent?
        end
      end

      def next_time(from = Time.current)
        return unless valid?

        to_time(cron.next_time(from.utc))
      end

      def upcoming(count, from = Time.current)
        return [] unless valid?

        times = []
        cursor = from
        count.times do
          cursor = next_time(cursor)
          times << cursor.in_time_zone(zone)
        end
        times
      end

      private

      def zone = @zone ||= ActiveSupport::TimeZone[time_zone]

      def expression = PRESETS.fetch(cron_string, cron_string)

      def cron
        return @cron if defined?(@cron)

        @cron = (expression.split.size == 5) ? Fugit::Cron.parse("#{expression} #{zone.tzinfo.identifier}") : nil
      end

      def too_frequent?
        times = [Time.current]
        FREQUENCY_SAMPLE.times { times << to_time(cron.next_time(times.last.utc)) }
        times.drop(1).each_cons(2).any? { |earlier, later| later - earlier < min_interval }
      end

      def to_time(eo_time) = Time.zone.at(eo_time.to_f)
    end
  end
end
