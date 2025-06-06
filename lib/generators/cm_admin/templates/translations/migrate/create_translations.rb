class CreateTranslations < ActiveRecord::Migration[7.2]
  def change
    create_table :translations do |t|
      t.integer :locale, default: 0
      t.string :key, null: false
      t.text :value

      t.timestamps
    end
    add_index :translations, %i[locale key], unique: true
  end
end
