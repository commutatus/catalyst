# frozen_string_literal: true

require "fugit"

module Catalyst
  # Scheduled workflows stored as data (Catalyst::Workflow). A definition names a target model and a list of steps; each
  # step kind validates its own settings against fixed lists and the model's DSL, so nothing stored is ever evaluated.
  # One sidekiq-cron entry (the dispatcher) wakes every minute and enqueues the workflows that are due.
  module Workflows
    MAX_STEPS = 10
    MAX_ROWS = 500
    MAX_DEFINITION_BYTES = 16.kilobytes
    MIN_INTERVAL = 1.hour
    AUTO_PAUSE_AFTER = 3
    STUCK_RUN_AFTER = 1.hour
    LOST_ENQUEUE_AFTER = 10.minutes
    QUEUE = "ct_workflows"
    DISPATCHER_JOB_NAME = "catalyst_workflow_dispatcher"

    Error = Class.new(StandardError)

    class << self
      def step_kinds
        @step_kinds ||= {
          "query" => Steps::Query,
          "condition" => Steps::Condition,
          "deliver" => Steps::Deliver
        }
      end

      # Host apps can add their own kinds; a kind must subclass Catalyst::Workflows::Steps::Base.
      def register_step(name, klass)
        step_kinds[name.to_s] = klass
      end

      def available?
        Catalyst::Workflow.table_exists?
      rescue ActiveRecord::ActiveRecordError
        false
      end

      def schedule_dispatcher!
        return unless available?

        Sidekiq::Cron::Job.create(name: DISPATCHER_JOB_NAME, cron: "* * * * *", class: "Catalyst::WorkflowDispatchWorker",
          queue: QUEUE, namespace: "ct_cron")
      end

      # The message stored on a failed run and shown to its owner; unexpected errors stay generic and are reported.
      def failure_message(error)
        case error
        when Error, ArgumentError, ActiveRecord::RecordInvalid then error.message
        when ::Pundit::NotAuthorizedError then "the owner is no longer allowed to read these records"
        else "unexpected #{error.class.name}; it has been reported to the developers"
        end
      end

      def expected_failure?(error)
        [Error, ArgumentError, ActiveRecord::RecordInvalid, ::Pundit::NotAuthorizedError].any? { |klass| error.is_a?(klass) }
      end

      # Emails the owner after a failed run, on the first failure and again when the workflow is auto-paused. Used by
      # both the executor and the dispatcher's stuck-run recovery, so an owner hears about every failure either way.
      def notify_failure(workflow, run)
        paused = workflow.auto_paused?
        return unless paused || workflow.failure_streak == 1

        email = workflow.owner.try(:email)
        return if email.blank?

        Catalyst.send_email(
          to: email,
          subject: paused ? "Workflow paused: #{workflow.name}" : "Workflow failed: #{workflow.name}",
          body: failure_body(workflow, run, paused),
          button_text: ("View run" if run&.id),
          button_link: run&.id && Catalyst.record_url_for(run)
        )
      rescue => e
        Catalyst.report_error(e, workflow_id: workflow.id, workflow_run_id: run&.id)
      end

      def failure_body(workflow, run, paused)
        message = "\"#{workflow.name}\" failed: #{run.error_message}."
        return "#{message} It has failed #{workflow.failure_streak} times in a row and has been paused; resume it once the problem is fixed." if paused

        "#{message} It will try again at its next scheduled time."
      end

      # Runs the block with the user's identity and permissions, as a Sidekiq job has neither.
      def as_user(user)
        previous_user = ::Current.user
        previous_permissions = Catalyst::Current.user_permissions
        ::Current.user = user
        Catalyst::Current.user_permissions = nil
        Catalyst::Authorization.load_permissions(user)
        Catalyst::Current.user_permissions ||= Catalyst::Permission.none
        yield
      ensure
        ::Current.user = previous_user
        Catalyst::Current.user_permissions = previous_permissions
      end
    end
  end
end

loader = Zeitwerk::Loader.new
loader.push_dir(File.expand_path("workflows", __dir__), namespace: Catalyst::Workflows)
loader.setup
