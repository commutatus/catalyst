module Catalyst
  module Upgrade
    class CronJobReport
      def initialize(cron_jobs)
        @registered, unregistered = cron_jobs.partition(&:registered_job)
        @unregistered = unregistered.sort_by { |job| job.active? ? 0 : 1 }
      end

      def blocked? = @unregistered.any?(&:active?)

      def to_s
        lines = ["#{@registered.size} cron job(s) registered, #{@unregistered.size} not registered"]
        lines += ["", "Not registered:"] + @unregistered.map { |job| "  #{job.name} (#{job.status}): #{job.command}" } if @unregistered.any?
        lines += ["", "Review these rake tasks, then add the ones you want to config/initializers/catalyst.rb:", "", "  #{rake_setup}"] if rake_tasks.any?
        if others.any?
          lines += ["", "These are not rake tasks. Move each one to a rake task or a job class, register it, and select it on the cron job:"]
          lines += others.map { |job| "  #{job.name}: #{job.command}" }
        end
        lines.join("\n")
      end

      private

      def rake_tasks = @unregistered.filter_map { |job| CronJobs.rake_task_in(job.command) }.uniq

      def rake_setup = "config.cron_jobs.register_rake #{rake_tasks.map(&:inspect).join(", ")}"

      def others = @unregistered.reject { |job| CronJobs.rake_task_in(job.command) }
    end
  end
end
