# frozen_string_literal: true

class AddNotificationEmailsToCmCronJobs < ActiveRecord::Migration[8.1]
  def change
    add_column :cm_cron_jobs, :notification_emails, :text, array: true, default: []
    add_column :cm_cron_jobs, :webhook_url, :string
  end
end
