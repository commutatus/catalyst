# Adds expiry_on to ct_form_drafts (no backfill — existing rows stay NULL and are
# never purged) and seeds an ACTIVE daily cm-admin cron job that destroys drafts
# whose expiry_on has passed. destroy_all runs CtFormDraft's before_destroy,
# which purges staged Active Storage blobs.
class AddCtFormDraftExpiryAndCleanupCronJob < ActiveRecord::Migration[8.1]
  def up
    add_column :ct_form_drafts, :expiry_on, :date

    # Raw SQL keeps this migration working when Redis is down at deploy time —
    # creating via the model would try to register the Sidekiq cron entry in
    # after_save_commit. The job is scheduled on the next Sidekiq boot instead
    # (see lib/cm_admin/engine.rb). status: 1 = active.
    execute <<~SQL
      INSERT INTO cm_cron_jobs (name, cron_string, command, status, created_at, updated_at)
      SELECT 'Clean expired form drafts', '@daily',
             'bin/rails runner "CtFormDraft.where(''expiry_on <= ?'', Date.current).destroy_all"',
             1, NOW(), NOW()
      WHERE NOT EXISTS (SELECT 1 FROM cm_cron_jobs WHERE name = 'Clean expired form drafts')
    SQL
  end

  def down
    execute "DELETE FROM cm_cron_jobs WHERE name = 'Clean expired form drafts'"
    remove_column :ct_form_drafts, :expiry_on
  end
end
