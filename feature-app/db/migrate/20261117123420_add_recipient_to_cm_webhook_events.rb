class AddRecipientToCmWebhookEvents < ActiveRecord::Migration[8.0]
  def change
    unless column_exists?(:cm_webhook_events, :recipient_type)
      add_column :cm_webhook_events, :recipient_type, :string
    end
    unless column_exists?(:cm_webhook_events, :recipient_id)
      add_column :cm_webhook_events, :recipient_id, :bigint
    end
    unless index_exists?(:cm_webhook_events, %i[recipient_type recipient_id])
      add_index :cm_webhook_events, %i[recipient_type recipient_id]
    end
    unless column_exists?(:cm_webhook_events, :original_link)
      add_column :cm_webhook_events, :original_link, :string
    end
  end
end
