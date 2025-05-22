class CreateConstants < ActiveRecord::Migration[8.0]
  def change
    enable_extension :citext unless connection.extension_enabled?(:citext)

    create_table :constants do |t|
      t.citext :name
      t.citext :short_code
      t.references :parent, foreign_key: { to_table: :constants }
      t.integer :constant_type, null: false
      t.jsonb :meta
      t.integer :position

      t.timestamps
    end
  end
end
