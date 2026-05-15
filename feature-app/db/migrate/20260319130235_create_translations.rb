class CreateTranslations < ActiveRecord::Migration[8.0]
  def change
    create_table :translations, if_not_exists: true do |t|
      t.string :scope
      t.string :locale
      t.string :key
      t.text :value
      t.text :interpolations
      t.boolean :is_proc, default: false

      t.timestamps
    end
  end
end
