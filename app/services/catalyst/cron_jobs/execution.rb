# frozen_string_literal: true

require "open3"

module Catalyst
  module CronJobs
    class Execution
      def self.perform(log_id)
        log = Catalyst::CronJobLog.find_by(id: log_id)
        new(log).call if log&.claim!
      end

      def self.notify_failure(log, error_message)
        CronJobNotificationService.new.send_cron_job_failure(cron_job: log.cron_job, error_message:, log_url: log_url(log))
      rescue => e
        Sidekiq.logger.error "Failed to send cron job notification: #{e.message}"
      end

      def self.log_url(log)
        base_url = Rails.application.credentials[:be_url]
        return if base_url.blank?

        "#{base_url}#{Catalyst::Engine.mount_path}/ct_cron_job_logs/#{log.id}"
      end

      def initialize(log)
        @log = log
      end

      def call
        output = execute_command(@log.cron_job.command)
        @log.update!(status: :success, execution_log: output, completed_at: Time.current)
      rescue => e
        stack_trace = e.full_message(highlight: false, order: :top)
        @log.update!(status: :failed, execution_log: "#{e.message}\n\n#{stack_trace}", completed_at: Time.current)
        Sidekiq.logger.error "Cron job #{@log.cron_job_id} failed: #{e.message}"
        self.class.notify_failure(@log, e.message)
      end

      private

      def execute_command(command)
        logs = []

        Open3.popen3(command) do |_stdin, stdout, stderr, wait_thr|
          stdout.each_line do |line|
            timestamped_line = "[#{Time.current.strftime("%Y-%m-%d %H:%M:%S")}] #{line.strip}"
            logs << timestamped_line
            Sidekiq.logger.info timestamped_line
          end

          stderr.each_line do |line|
            timestamped_line = "[#{Time.current.strftime("%Y-%m-%d %H:%M:%S")}] ERROR: #{line.strip}"
            logs << timestamped_line
            Sidekiq.logger.error timestamped_line
          end

          exit_status = wait_thr.value
          raise "Command failed with exit status #{exit_status.exitstatus}" unless exit_status.success?
        end

        logs.join("\n")
      end
    end
  end
end
