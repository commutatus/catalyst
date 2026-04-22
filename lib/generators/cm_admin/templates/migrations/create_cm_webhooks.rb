class CreateCmWebhooks < ActiveRecord::Migration[8.1]
  def change
    create_table :cm_webhooks do |t|
      t.string :url, null: false
      t.integer :status, null: false, default: 0
      t.references :webhookable, polymorphic: true, null: false
      t.timestamps
    end
    
    add_index :cm_webhooks, [:webhookable_type, :webhookable_id], name: "index_cm_webhooks_on_webhookable"
    add_index :cm_webhooks, :status
  end
end
