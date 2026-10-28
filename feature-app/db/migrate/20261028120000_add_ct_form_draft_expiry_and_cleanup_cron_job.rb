# Adds expiry_on to ct_form_drafts (no backfill — existing rows stay NULL and are
# never purged) and seeds an ACTIVE daily cm-admin cron job that destroys drafts
# whose expiry_on has passed. destroy_all runs CtFormDraft's before_destroy,
# which purges staged Active Storage blobs.
class AddCtFormDraftExpiryAndCleanupCronJob < ActiveRecord::Migration[8.1]
  def up
    add_column :ct_form_drafts, :expiry_on, :date

    CmCronJob.find_or_create_by!(name: "Clean expired form drafts") do |job|
      job.cron_string = "@daily"
      job.command = %(bin/rails runner "CtFormDraft.where('expiry_on <= ?', Date.current).destroy_all")
      job.status = :active
    end
  rescue Redis::CannotConnectError
    # CmCronJob's after_save_commit registers the Sidekiq cron entry, which needs
    # Redis. During deploys (e.g. review-app releases) Redis may not be up yet;
    # the job is registered on the next Sidekiq boot (see lib/cm_admin/engine.rb).
    warn "Clean expired form drafts could not be scheduled yet"
  end

  def down
    CmCronJob.find_by(name: "Clean expired form drafts")&.destroy
    remove_column :ct_form_drafts, :expiry_on
  rescue Redis::CannotConnectError
    remove_column :ct_form_drafts, :expiry_on
  end
end
