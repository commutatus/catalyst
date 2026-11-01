class CreateJobTables < ActiveRecord::Migration[8.1]
  def change
    create_table :jobs do |t|
      t.string :title, null: false
      t.text :description
      t.integer :status, null: false, default: 0

      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end

    create_table :job_questions do |t|
      t.references :job, null: false, foreign_key: true
      t.text :question, null: false
      t.boolean :is_required, null: false, default: true

      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end

    create_table :job_applications do |t|
      t.references :job, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end
    add_index :job_applications, %i[job_id user_id], unique: true

    create_table :job_application_answers do |t|
      t.references :job_application, null: false, foreign_key: true
      t.references :job_question, null: false, foreign_key: true
      t.text :answer

      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}

      t.timestamps
    end
    add_index :job_application_answers, %i[job_application_id job_question_id], unique: true
  end
end
