class CreateExpenseClaims < ActiveRecord::Migration[8.0]
  def change
    create_table :expense_claims do |t|
      t.string :title, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.string :status, null: false
      t.integer :payment_state, null: false, default: 0
      t.text :rejection_comment
      t.text :revision_comment
      t.datetime :submitted_at
      t.references :user, foreign_key: true
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}
      t.timestamps
    end
    add_index :expense_claims, :status
  end
end
