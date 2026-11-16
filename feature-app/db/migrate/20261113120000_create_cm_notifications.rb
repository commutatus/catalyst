class CreateCmNotifications < ActiveRecord::Migration[8.1]
  def up
    # Older schema.rb versions carry an unrelated cm_notifications table with a different shape;
    # drop it so create_table below doesn't skip a stale table.
    drop_table :cm_notifications, if_exists: true

    create_table :cm_notifications, if_not_exists: true do |t|
      # A user, a role, or nil for everyone.
      t.references :recipient, polymorphic: true, null: true
      t.string :title, null: false
      t.text :body
      t.integer :level, null: false, default: 0
      t.integer :display, null: false, default: 0
      t.string :link
      t.string :link_text
      t.datetime :expires_at
      t.timestamps
    end

    create_table :cm_notification_receipts, if_not_exists: true do |t|
      t.references :cm_notification, null: false, foreign_key: true, index: false
      t.bigint :user_id, null: false
      t.datetime :read_at
      t.datetime :dismissed_at
      t.timestamps
    end

    add_index :cm_notification_receipts, [:cm_notification_id, :user_id], unique: true,
      name: :index_cm_notification_receipts_on_notification_and_user, if_not_exists: true
    add_index :cm_notification_receipts, :user_id, if_not_exists: true
  end

  def down
    drop_table :cm_notification_receipts, if_exists: true
    drop_table :cm_notifications, if_exists: true
  end
end
