# Creates an ACTIVE cm-admin cron job that purges CtFormDraft records older
# than 30 days (based on created_at). destroy_all runs CtFormDraft's
# before_destroy callback, which purges staged Active Storage blobs.
class CreateCtFormDraftCleanupCronJob < ActiveRecord::Migration[8.1]
  JOB_NAME = "Purge expired form drafts"
  COMMAND = %(bin/rails runner "CtFormDraft.where('created_at < ?', 30.days.ago).destroy_all")

  REDIS_CONNECTION_ERRORS = []
  REDIS_CONNECTION_ERRORS << RedisClient::CannotConnectError if defined?(RedisClient::CannotConnectError)
  REDIS_CONNECTION_ERRORS << Redis::CannotConnectError if defined?(Redis::CannotConnectError)

  def up
    CmCronJob.find_or_create_by!(name: JOB_NAME) do |job|
      job.cron_string = "@monthly" # 0 0 1 * * — first of every month at midnight
      job.command = COMMAND
      job.status = :active
    end
  rescue StandardError => e
    # CmCronJob's after_save_commit registers the Sidekiq cron entry, which needs
    # Redis. During deploys (e.g. review-app releases) Redis may not be up yet;
    # the job is registered on the next Sidekiq boot (see lib/cm_admin/engine.rb).
    raise unless redis_connection_error?(e)

    warn "Could not schedule cron job #{JOB_NAME.inspect} (Redis unavailable): #{e.message}"
  end

  def down
    CmCronJob.find_by(name: JOB_NAME)&.destroy
  rescue StandardError => e
    raise unless redis_connection_error?(e)

    warn "Could not remove cron job #{JOB_NAME.inspect} from Sidekiq (Redis unavailable): #{e.message}"
  end

  private

  def redis_connection_error?(error)
    REDIS_CONNECTION_ERRORS.any? { |klass| error.is_a?(klass) }
  end
end