# frozen_string_literal: true

require "fugit"

module Catalyst
  # Database-driven scheduling shared by everything Catalyst runs on a cron schedule. One sidekiq-cron entry (the
  # dispatcher) wakes every minute; the schedule itself lives in each model's next_run_at, so restarting Sidekiq never
  # loses or duplicates a job. Catalyst::Schedulable describes what a scheduled model provides.
  module Scheduling
    DISPATCHER_JOB_NAME = "catalyst_scheduler"
    DISPATCHER_QUEUE = "ct_scheduler"
    LEGACY_WORKER = "CronJobWorker"

    class << self
      # Class names, not classes, so code reloading in development never keeps a stale class.
      def schedulables = @schedulables ||= ["Catalyst::CronJob"]

      def register(class_name)
        schedulables << class_name.to_s unless schedulables.include?(class_name.to_s)
      end

      def schedule_dispatcher!
        Sidekiq::Cron::Job.create(name: DISPATCHER_JOB_NAME, cron: "* * * * *", class: "Catalyst::SchedulerDispatchWorker",
          queue: DISPATCHER_QUEUE)
      end

      # Cron jobs used to have one sidekiq-cron entry each; left in Redis they would run every job a second time.
      def remove_legacy_cron_entries!
        Sidekiq::Cron::Job.all.each { |job| job.destroy if job.klass.to_s == LEGACY_WORKER }
      end
    end
  end
end

loader = Zeitwerk::Loader.new
loader.push_dir(File.expand_path("scheduling", __dir__), namespace: Catalyst::Scheduling)
loader.setup
