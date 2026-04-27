# frozen_string_literal: true

class CronJobWorker
  include Sidekiq::Worker
  require 'open3'

  sidekiq_options queue: :cm_cron, retry: false

  def perform(cron_job_id)
    cron_job = CmCronJob.find(cron_job_id)

    cron_job_log = cron_job.cron_job_logs.create!(
      status: :processing,
      started_at: Time.current
    )

    begin
      output = execute_command(cron_job.command)

      cron_job_log.update!(
        status: :success,
        execution_log: output,
        completed_at: Time.current
      )
    rescue StandardError => e
      stack_trace = e.full_message(highlight: true, order: :top)

      cron_job_log.update!(
        status: :failed,
        execution_log: "#{e.message}\n\n#{stack_trace}",
        completed_at: Time.current
      )

      Sidekiq.logger.error "CronJobWorker failed: #{e.message}"
      Sidekiq.logger.error stack_trace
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
    Sidekiq.logger.error "Failed to send cron job notification: #{e.message}"
  end

  def build_log_url(cron_job_log)
    # Note: This follows the standard pattern used across the codebase (see cm_comment.rb, exportable.rb, file_import.rb, generate_export_file_job.rb)
    # A dedicated URL builder helper could be created in a future PR for consistency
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
        Sidekiq.logger.info timestamped_line
        $stdout.puts timestamped_line
      end

      stderr.each_line do |line|
        timestamped_line = "[#{Time.current.strftime('%Y-%m-%d %H:%M:%S')}] ERROR: #{line.strip}"
        logs << timestamped_line
        Sidekiq.logger.error timestamped_line
        $stdout.puts timestamped_line
      end

      exit_status = wait_thr.value
      raise "Command failed with exit status #{exit_status.exitstatus}" unless exit_status.success?
    end

    logs.join("\n")
  end
end
