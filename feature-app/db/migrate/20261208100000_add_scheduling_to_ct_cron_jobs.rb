class AddSchedulingToCtCronJobs < ActiveRecord::Migration[8.1]
  def change
    add_column :ct_cron_jobs, :time_zone, :string, null: false, default: "UTC"
    add_column :ct_cron_jobs, :next_run_at, :datetime, if_not_exists: true
    add_index :ct_cron_jobs, [:status, :next_run_at], if_not_exists: true

    add_column :ct_cron_job_logs, :scheduled_for, :datetime
    add_column :ct_cron_job_logs, :trigger, :string, null: false, default: "schedule"
    add_index :ct_cron_job_logs, [:cron_job_id, :scheduled_for], unique: true, if_not_exists: true
  end
end
