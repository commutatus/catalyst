# frozen_string_literal: true

require 'open3'

class CronJobExecutionJob < ActiveJob::Base
  queue_as :cm_jobs

  def perform(cron_job_id)
    cron_job = CmCronJob.find(cron_job_id)

    cron_job_log = cron_job.cron_job_logs.create!(
      status: :processing,
      started_at: Time.current
    )

    Rails.logger.tagged("CronJob:#{cron_job.name}", "Log##{cron_job_log.id}") do
      output = execute_command(cron_job.command)

      cron_job_log.update!(
        status: :success,
        execution_log: output,
        completed_at: Time.current
      )

      cron_job.update_next_run_at!
    rescue StandardError => e
      stack_trace = e.full_message(highlight: true, order: :top)

      cron_job_log.update!(
        status: :failed,
        execution_log: "#{e.message}\n\n#{stack_trace}",
        completed_at: Time.current
      )

      Rails.logger.error "CronJobExecutionJob failed: #{e.message}"
      Rails.logger.error stack_trace
      send_failure_notification(cron_job:, cron_job_log:, error: e)
    end
  end

  private

  def send_failure_notification(cron_job:, cron_job_log:, error:)
    log_url = build_log_url(cron_job_log)
    error_message = error.message

    CronJobNotificationService.new.send_cron_job_failure(
      cron_job:,
      error_message:,
      log_url:
    )
  rescue StandardError => e
    Rails.logger.error "Failed to send cron job notification: #{e.message}"
  end

  def build_log_url(cron_job_log)
    base_url = Rails.application.credentials[:be_url]
    return nil unless base_url.present?

    "#{base_url}/cm_admin/cm_cron_job_logs/#{cron_job_log.id}"
  end

  def execute_command(command)
    logs = []

    Open3.popen3(command) do |_stdin, stdout, stderr, wait_thr|
      stdout.each_line do |line|
        timestamped_line = "[#{Time.current.strftime('%Y-%m-%d %H:%M:%S')}] #{line.strip}"
        logs << timestamped_line
        Rails.logger.info timestamped_line
        $stdout.puts timestamped_line
      end

      stderr.each_line do |line|
        timestamped_line = "[#{Time.current.strftime('%Y-%m-%d %H:%M:%S')}] ERROR: #{line.strip}"
        logs << timestamped_line
        Rails.logger.error timestamped_line
        $stdout.puts timestamped_line
      end

      exit_status = wait_thr.value
      raise "Command failed with exit status #{exit_status.exitstatus}" unless exit_status.success?
    end

    logs.join("\n")
  end
end
