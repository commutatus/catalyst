class AddCreatedByToCmComments < ActiveRecord::Migration[7.0]
  def change
    add_column :cm_comments, :created_by_name, :string
    add_column :cm_comments, :created_by_email, :string
  end
end
