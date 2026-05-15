class CreateCmUserMentions < ActiveRecord::Migration[8.0]
  def change
    create_table :cm_user_mentions, if_not_exists: -> { table_exists?(:cm_user_mentions) } do |t|
      t.references :mentioned, polymorphic: true
      t.references :mentionable, polymorphic: true

      t.timestamps
    end
  end
end
