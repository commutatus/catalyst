class AddUniqueIndexToCmWebhookEvents < ActiveRecord::Migration[8.1]
  def up
    execute <<-SQL.squish
      DELETE FROM cm_webhook_events a
      USING cm_webhook_events b
      WHERE a.id > b.id
        AND a.cm_service IS NOT DISTINCT FROM b.cm_service
        AND a.event_id IS NOT DISTINCT FROM b.event_id
        AND a.event_type IS NOT DISTINCT FROM b.event_type
    SQL

    unless index_exists?(:cm_webhook_events, %i[cm_service event_id event_type], name: "idx_cm_webhook_events_service_event_dedupe")
      add_index :cm_webhook_events, %i[cm_service event_id event_type],
        unique: true,
        name: "idx_cm_webhook_events_service_event_dedupe"
    end
  end

  def down
    if index_exists?(:cm_webhook_events, %i[cm_service event_id event_type], name: "idx_cm_webhook_events_service_event_dedupe")
      remove_index :cm_webhook_events, name: "idx_cm_webhook_events_service_event_dedupe"
    end
  end
end
