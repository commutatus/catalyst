class CreateBillingInvoices < ActiveRecord::Migration[8.0]
  def change
    create_table :billing_invoices do |t|
      t.string :number, null: false
      t.string :customer_name
      t.decimal :amount, precision: 12, scale: 2
      t.date :issued_on
      t.integer :status, null: false, default: 0
      t.timestamps
    end

    create_table :billing_line_items do |t|
      t.references :invoice, null: false, foreign_key: {to_table: :billing_invoices}
      t.string :description, null: false
      t.integer :quantity, null: false, default: 1
      t.timestamps
    end
  end
end
