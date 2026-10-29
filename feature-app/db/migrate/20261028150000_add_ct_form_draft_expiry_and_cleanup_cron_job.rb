class AddCtFormDraftExpiryAndCleanupCronJob < ActiveRecord::Migration[8.1]
  def up
    add_column :ct_form_drafts, :expiry_at, :datetime

    execute <<~SQL
      INSERT INTO cm_cron_jobs (name, cron_string, command, status, created_at, updated_at)
      SELECT 'Clean expired form drafts', '@daily',
             'bin/rails runner "CtFormDraft.where(''expiry_at <= ?'', Time.current).destroy_all"',
             1, NOW(), NOW()
      WHERE NOT EXISTS (SELECT 1 FROM cm_cron_jobs WHERE name = 'Clean expired form drafts')
    SQL
  end

  def down
    execute "DELETE FROM cm_cron_jobs WHERE name = 'Clean expired form drafts'"
    remove_column :ct_form_drafts, :expiry_at
  end
end
