class CreateCtFormDrafts < ActiveRecord::Migration[8.1]
  def change
    create_table :ct_form_drafts do |t|
      t.references :owner, polymorphic: true, null: false
      t.string :ar_model_name, null: false
      t.string :ar_action_name, null: false
      t.string :record_id, null: false, default: 'new'
      t.jsonb :data, default: {}
      t.jsonb :attachments, default: {}
      t.integer :step_index
      t.jsonb :error_report, default: {}
      t.datetime :saved_at

      t.timestamps
    end

    add_index :ct_form_drafts,
              %i[owner_type owner_id ar_model_name ar_action_name record_id],
              unique: true,
              name: :index_ct_form_drafts_on_owner_and_context
  end
end
