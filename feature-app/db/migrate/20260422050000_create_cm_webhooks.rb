class CreateCmWebhooks < ActiveRecord::Migration[8.1]
  def change
    create_table :cm_webhooks do |t|
      t.string :url, null: false
      t.references :webhookable, polymorphic: true, null: false
      t.timestamps
    end

    return if index_exists?(:cm_webhooks, %i[webhookable_type webhookable_id])

    add_index :cm_webhooks, %i[webhookable_type webhookable_id], name: "index_cm_webhooks_on_webhookable"
  end
end
