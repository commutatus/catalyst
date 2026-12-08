# frozen_string_literal: true

module Catalyst
  module Scheduling
    # Runs every minute (Catalyst::SchedulerDispatchWorker). For each registered model it claims the due records with
    # SKIP LOCKED, so several Sidekiq processes can dispatch at once without double-booking, books one run per scheduled
    # time and moves each record to its next time counted from now, so an outage never runs a backlog.
    class Dispatcher
      BATCH_SIZE = 100
      MAX_BATCHES = 10
      REQUIRED_COLUMNS = %w[cron_string time_zone next_run_at status].freeze

      def self.call(now: Time.current) = new(now).call

      def initialize(now)
        @now = now
      end

      def call
        Scheduling.schedulables.sum { |name| dispatch(name.constantize) }
      end

      private

      def dispatch(model)
        return 0 unless ready?(model)

        schedule_unscheduled(model)
        dispatched = 0
        MAX_BATCHES.times do
          count = dispatch_batch(model)
          dispatched += count
          break if count < BATCH_SIZE
        end
        model.recover_stuck_runs(@now)
        dispatched
      rescue => e
        Catalyst.report_error(e, schedulable: model.name)
        0
      end

      # A host that has not run the scheduling migration yet keeps booting; its jobs wait until it does.
      def ready?(model)
        model.table_exists? && (REQUIRED_COLUMNS - model.column_names).empty?
      end

      # Rows inserted with SQL, or saved before this dispatcher existed, have no next_run_at yet.
      def schedule_unscheduled(model)
        model.unscheduled.limit(BATCH_SIZE).each do |record|
          next_time = record.schedule.next_time(@now)
          if next_time.nil?
            Rails.logger.warn("catalyst: #{model.name} ##{record.id} has an invalid schedule: #{record.schedule.errors.to_sentence}")
            next
          end

          record.update_columns(next_run_at: next_time, updated_at: @now)
        end
      end

      def dispatch_batch(model)
        run_ids = []
        count = 0
        model.transaction do
          due = model.due(@now).order(:next_run_at).limit(BATCH_SIZE).lock("FOR UPDATE SKIP LOCKED").to_a
          count = due.size
          due.each do |record|
            scheduled_for = record.next_run_at
            record.update_columns(next_run_at: record.schedule.next_time(@now), updated_at: @now)
            run_ids << record.book_run(scheduled_for, @now)
          end
        end
        run_ids.compact.each { |run_id| model.enqueue_run(run_id) }
        count
      end
    end
  end
end
