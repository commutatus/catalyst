# frozen_string_literal: true

require "fugit"

module Catalyst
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
