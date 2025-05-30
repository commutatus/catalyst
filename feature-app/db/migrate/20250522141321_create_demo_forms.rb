class CreateDemoForms < ActiveRecord::Migration[7.0]
  def change
    create_table :demo_forms do |t|
      t.integer :age
      t.decimal :price
      t.string :name
      t.references :user, null: false, foreign_key: true
      t.bigint :tag_ids, array: true, default: []
      t.integer :status, default: 0
      t.text :description
      t.boolean :is_active
      t.boolean :is_featured
      t.date :birth_date
      t.datetime :last_login_at
      t.references :currency, foreign_key: { to_table: :constants }
      t.bigint :category_ids, array: true, default: []
      t.string :preference
      t.string :form_url
      t.timestamps
    end
  end
end
