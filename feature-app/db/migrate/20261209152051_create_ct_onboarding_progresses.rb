class CreateCtOnboardingProgresses < ActiveRecord::Migration[8.1]
  def change
    create_table :ct_onboarding_progresses do |t|
      t.references :owner, polymorphic: true, null: false
      t.string :key, null: false
      t.datetime :announced_at
      t.datetime :completed_at
      t.datetime :dismissed_at
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end

    add_index :ct_onboarding_progresses, %i[owner_type owner_id key], unique: true,
      name: :index_ct_onboarding_progresses_uniqueness
  end
end
