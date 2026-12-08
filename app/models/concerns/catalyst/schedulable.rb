# frozen_string_literal: true

module Catalyst
  # Gives a model a cron schedule that Catalyst::Scheduling::Dispatcher runs from the database: cron_string and
  # time_zone describe it and next_run_at is when it is next due. The model needs a status enum with an `active` value
  # and must implement #book_run, .enqueue_run and .recover_stuck_runs.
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
      # The shortest gap allowed between two runs; nil allows every minute.
      def schedule_min_interval = nil

      def enqueue_run(_run_id) = raise(NotImplementedError, "#{name} must implement .enqueue_run")

      def recover_stuck_runs(_now) = raise(NotImplementedError, "#{name} must implement .recover_stuck_runs")
    end

    def schedule = Catalyst::Scheduling::Schedule.new(cron_string, time_zone, min_interval: self.class.schedule_min_interval)

    # Records one run for scheduled_for and returns its id, or nil when there is nothing to run. Booking a time that is
    # already booked must do nothing, as the dispatcher can book the same time again after a crash.
    def book_run(_scheduled_for, _now) = raise(NotImplementedError, "#{self.class.name} must implement #book_run")

    private

    def schedule_is_valid
      return if cron_string.blank? || time_zone.blank?

      schedule.errors.each { |message| errors.add(:cron_string, message) }
    end

    def reschedule_needed? = new_record? || (changed & SCHEDULE_ATTRIBUTES).any?

    # Counted from now, so a schedule that was off, or missed during an outage, never runs a backlog.
    def schedule_next_run
      self.next_run_at = active? ? schedule.next_time : nil
    end
  end
end
