class CreateCtFormDrafts < ActiveRecord::Migration[8.1]
  def change
    drop_table :ct_form_drafts if table_exists?(:ct_form_drafts)

    create_table :ct_form_drafts do |t|
      t.references :owner, polymorphic: true, null: false
      t.string :form_id, null: false
      t.string :ar_model_name, null: false
      t.string :ar_action_name, null: false
      t.string :record_id, null: false, default: "new"
      t.jsonb :data, default: {}
      t.jsonb :attachments, default: {}
      t.integer :step_index

      t.timestamps
    end

    add_index :ct_form_drafts, :form_id, unique: true
    add_index :ct_form_drafts, %i[owner_type owner_id]
  end
end
