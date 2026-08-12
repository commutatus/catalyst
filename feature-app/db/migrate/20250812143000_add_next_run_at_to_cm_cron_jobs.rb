class AddNextRunAtToCmCronJobs < ActiveRecord::Migration[7.0]
  def change
    add_column :cm_cron_jobs, :next_run_at, :datetime
  end
end
