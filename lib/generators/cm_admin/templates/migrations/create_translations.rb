class CreateTranslations < ActiveRecord::Migration[7.2]
  def change
    create_table :translations do |t|
      t.string :scope
      t.string :locale
      t.string :key
      t.text :value
      t.text :interpolations
      t.boolean :is_proc, default: false

      t.timestamps
    end
    
    # Add indexes for performance optimization
    add_index :translations, :locale
    add_index :translations, :key
    add_index :translations, [:locale, :key]
    add_index :translations, [:locale, :key, :scope], unique: true
  end
end
