class CreateArticles < ActiveRecord::Migration[8.0]
  def change
    create_table :articles do |t|
      t.string :title
      t.text :content
      t.datetime :published_at
      t.boolean :published, default: false
      t.integer :category, default: 0

      t.timestamps
    end
  end