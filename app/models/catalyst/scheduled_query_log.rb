# frozen_string_literal: true

class Catalyst::ScheduledQueryLog < ApplicationRecord
  self.table_name = "ct_scheduled_query_logs"

  include Trackable
  include Catalyst::Admin::ScheduledQueryLog

  belongs_to :scheduled_query, class_name: "Catalyst::ScheduledQuery", foreign_key: :scheduled_query_id, touch: :last_run_at

  after_save_commit :keep_last_10_records

  delegate :name, to: :scheduled_query, prefix: true, allow_nil: true

  enum :status, %i[scheduled processing success failed]

  def scheduled_query_link
    "#{Catalyst::Engine.mount_path}/ct_scheduled_queries/#{scheduled_query_id}"
  end

  def duration
    return unless started_at

    end_time = completed_at || (Time.current if processing?)
    return unless end_time

    elapsed_seconds = [(end_time - started_at).to_i, 0].max
    minutes, seconds = elapsed_seconds.divmod(60)
    hours, minutes = minutes.divmod(60)

    format("%02d:%02d:%02d", hours, minutes, seconds)
  end

  def format_log_output
    return unless execution_log

    execution_log.split("\n").map { |line| "<p>#{ERB::Util.html_escape(line)}</p>" }.join
  end

  private

  def keep_last_10_records
    logs_to_delete = scheduled_query.scheduled_query_logs.order(created_at: :desc).offset(10)

    logs_to_delete.destroy_all if logs_to_delete.any?
  end
end
