class CreateBlogTables < ActiveRecord::Migration[8.1]
  def change
    create_table :blog_categories do |t|
      t.string :name, null: false
      t.string :slug
      t.references :color, foreign_key: {to_table: :constants}
      t.timestamps
    end
    add_index :blog_categories, :slug, unique: true

    create_table :blog_posts do |t|
      t.string :title, null: false
      t.text :description
      t.integer :status, default: 0, null: false
      t.string :slug
      t.boolean :is_featured, default: false, null: false
      t.datetime :published_at
      t.datetime :archived_at
      t.references :user, foreign_key: true
      t.references :blog_category, foreign_key: true
      t.timestamps
    end
  end
end
