class CreateCmSupportTicketUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :cm_support_ticket_users do |t|
      t.references :cm_support_ticket, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
  end
end
