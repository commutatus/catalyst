# frozen_string_literal: true

class CronJobWorker
  include Sidekiq::Worker
  require 'open3'

  sidekiq_options queue: :cm_cron

  def perform(cron_job_id)
    cron_job = CmCronJob.find(cron_job_id)

    cron_job.cron_job_logs.create(
      status_change_log: (cron_job.cron_job_logs.last&.status_change_log || {}).merge({ status: 'processing',
                                                                                        output: '' })
    )

    begin
      output = execute_command(cron_job.command)

      cron_job.cron_job_logs.last.update(
        status_change_log: (cron_job.cron_job_logs.last&.status_change_log || {}).merge({ status: 'success',
                                                                                          output: output }),
        completed_at: Time.current
      )
    rescue StandardError => e
      # Capture the full stack trace
      stack_trace = e.full_message(highlight: false, order: :top)

      cron_job.cron_job_logs.create(
        status_change_log: (cron_job.cron_job_logs.last&.status_change_log || {}).merge({ status: 'failed',
                                                                                          output: "#{e.message}\n\n#{stack_trace}" }),
        completed_at: Time.current
      )

      # Log the error and stack trace to Sidekiq logs
      Sidekiq.logger.error "CronJobWorker failed: #{e.message}"
      Sidekiq.logger.error stack_trace
    end
  end

  private

  def execute_command(command)
    logs = [] # Collect logs here

    Open3.popen3(command) do |_stdin, stdout, stderr, wait_thr|
      stdout.each_line do |line|
        timestamped_line = "[#{Time.current.strftime('%Y-%m-%d %H:%M:%S')}] #{line.strip}"
        logs << timestamped_line # Add to logs
        Sidekiq.logger.info timestamped_line
        $stdout.puts timestamped_line # Write to $stdout for live updates
      end

      stderr.each_line do |line|
        timestamped_line = "[#{Time.current.strftime('%Y-%m-%d %H:%M:%S')}] ERROR: #{line.strip}"
        logs << timestamped_line # Add to logs
        Sidekiq.logger.error timestamped_line
        $stdout.puts timestamped_line # Write to $stdout for live updates
      end

      exit_status = wait_thr.value
      raise "Command failed with exit status #{exit_status.exitstatus}" unless exit_status.success?
    end

    logs.join("\n") # Return the collected logs as a single string
  end
end
