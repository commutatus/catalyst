class CreateCmCronJobLogs < ActiveRecord::Migration[7.0]
  def change
    create_table :cm_cron_job_logs do |t|
      t.references :cron_job, null: false, foreign_key: { to_table: :cm_cron_jobs }
      t.jsonb :status_change_log, default: {}
      t.datetime :completed_at

      t.timestamps
    end
  end
end
