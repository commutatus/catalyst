class CreateCmComments < ActiveRecord::Migration[8.0]
  def change
    create_table :cm_comments, if_not_exists: true do |t|
      t.references :commenter, polymorphic: true
      t.references :commentable, polymorphic: true
      t.timestamps
    end
  end
end
