module Catalyst
  module Workflows
    # Runs every minute. Claims the workflows that are due with SKIP LOCKED, so several Sidekiq processes can dispatch at
    # once without double-booking, records one run per scheduled time (a unique index makes a repeat a no-op) and moves
    # each workflow to its next time counted from now, which skips anything missed during an outage.
    class Dispatcher
      BATCH_SIZE = 100
      MAX_BATCHES = 10

      def self.call(now: Time.current) = new(now).call

      def initialize(now)
        @now = now
      end

      def call
        dispatched = 0
        MAX_BATCHES.times do
          count = dispatch_batch
          dispatched += count
          break if count < BATCH_SIZE
        end
        recover_lost_runs
        dispatched
      end

      private

      def dispatch_batch
        run_ids = []
        count = 0
        Catalyst::Workflow.transaction do
          due = Catalyst::Workflow.due(@now).order(:next_run_at).limit(BATCH_SIZE).lock("FOR UPDATE SKIP LOCKED").to_a
          count = due.size
          due.each { |workflow| run_ids << book_run(workflow) }
        end
        run_ids.compact.each { |run_id| Catalyst::WorkflowRunWorker.perform_async(run_id) }
        count
      end

      def book_run(workflow)
        scheduled_for = workflow.next_run_at
        workflow.update_columns(next_run_at: workflow.schedule.next_time(@now), updated_at: @now)
        return if workflow.current_version_id.nil?

        run = Catalyst::WorkflowRun.insert_all(
          [{workflow_id: workflow.id, workflow_version_id: workflow.current_version_id, scheduled_for:, trigger: "schedule",
            state: Catalyst::WorkflowRun.states[:queued], created_at: @now, updated_at: @now}],
          unique_by: %i[workflow_id scheduled_for], returning: %w[id]
        )
        run.rows.first&.first
      end

      # A run whose enqueue was lost (a crash between commit and push) is pushed again; one stuck running past the
      # timeout (a killed worker) is failed so its workflow keeps its failure count honest.
      def recover_lost_runs
        Catalyst::WorkflowRun.queued.where(created_at: ..(@now - LOST_ENQUEUE_AFTER)).limit(BATCH_SIZE).pluck(:id)
          .each { |run_id| Catalyst::WorkflowRunWorker.perform_async(run_id) }

        Catalyst::WorkflowRun.running.where(started_at: ..(@now - STUCK_RUN_AFTER)).limit(BATCH_SIZE).find_each do |run|
          run.update!(state: :failed, error_message: "the run did not finish within #{STUCK_RUN_AFTER.inspect}", completed_at: @now)
          workflow = run.workflow
          workflow.record_failure!
          Workflows.notify_failure(workflow, run)
        end
      end
    end
  end
end
