class AddBasicColToArticles < ActiveRecord::Migration[8.0]
  def change
    add_column :articles, :readed, :string, default: 'no', null: false
    add_column :articles, :reviewed, :boolean
    add_column :articles, :tags, :integer, array: true, default: []
  end
end
