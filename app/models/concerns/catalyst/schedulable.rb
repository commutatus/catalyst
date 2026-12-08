# frozen_string_literal: true

module Catalyst
  # Gives a model a DB-stored cron schedule (next_run_at) that Catalyst::Scheduling::Dispatcher runs.
  module Schedulable
    extend ActiveSupport::Concern

    SCHEDULE_ATTRIBUTES = %w[cron_string time_zone status].freeze

    included do
      validates :cron_string, :time_zone, presence: true
      validate :schedule_is_valid
      before_save :schedule_next_run, if: :reschedule_needed?

      scope :due, ->(now = Time.current) { where(status: :active, next_run_at: ..now) }
      scope :unscheduled, -> { where(status: :active, next_run_at: nil) }
    end

    class_methods do
      def schedule_min_interval = nil

      def enqueue_run(_run_id) = raise(NotImplementedError, "#{name} must implement .enqueue_run")

      def recover_stuck_runs(_now) = raise(NotImplementedError, "#{name} must implement .recover_stuck_runs")
    end

    def schedule = Catalyst::Scheduling::Schedule.new(cron_string, time_zone, min_interval: self.class.schedule_min_interval)

    # Booking an already-booked time must do nothing, as the dispatcher can book the same time again after a crash.
    def book_run(_scheduled_for, _now) = raise(NotImplementedError, "#{self.class.name} must implement #book_run")

    private

    def schedule_is_valid
      return if cron_string.blank? || time_zone.blank?

      target = ActiveSupport::TimeZone[time_zone].nil? ? :time_zone : :cron_string
      schedule.errors.each { |message| errors.add(target, message) }
    end

    def reschedule_needed? = new_record? || (changed & SCHEDULE_ATTRIBUTES).any?

    # Counted from now, so a schedule that was off, or missed during an outage, never runs a backlog.
    def schedule_next_run
      self.next_run_at = active? ? schedule.next_time : nil
    end
  end
end
