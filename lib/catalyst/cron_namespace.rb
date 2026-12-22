module Catalyst
  module CronNamespace
    NAME = "ct_cron".freeze

    class << self
      # sidekiq-cron moves jobs in a namespace it doesn't know to the default one, and never runs them from ours.
      def register
        config = Sidekiq::Cron.configuration
        config.available_namespaces |= [NAME] if config.try(:available_namespaces).is_a?(Array)
      end

      # Older versions made ct_cron the default namespace, so it can still hold copies of the host app's jobs.
      def remove_stale_jobs(current_names)
        Sidekiq::Cron::Job.all(NAME).reject { |job| current_names.include?(job.name) }.each(&:destroy)
      end

      def clear
        Sidekiq::Cron::Job.all(NAME).each(&:destroy)
      end
    end
  end
end
