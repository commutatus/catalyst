class CreateProjectPlanningTables < ActiveRecord::Migration[8.0]
  def change
    create_table :projects do |t|
      t.citext :name, null: false
      t.string :formatted_id
      t.integer :status, null: false, default: 0
      t.jsonb :status_change_log, null: false, default: {}
      t.integer :team_capacity
      t.decimal :budget_amount, precision: 12, scale: 2
      t.string :focus_areas, array: true, null: false, default: []
      t.string :compliance_checks, array: true, null: false, default: []
      t.bigint :related_project_ids, array: true, null: false, default: []
      t.date :starts_on
      t.date :ends_on
      t.datetime :kickoff_at
      t.text :summary
      t.citext :contact_email
      t.string :contact_phone
      t.boolean :notifications_enabled, null: false, default: true
      t.boolean :sponsor_acknowledged, null: false, default: false
      t.string :delivery_mode
      t.string :billing_cycle
      t.string :theme_color, default: "#2563eb"
      t.string :intake_reference
      t.string :reporting_region
      t.date :review_on
      t.string :source_channel, default: "admin"
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}
      t.timestamps
    end
    add_index :projects, :name, unique: true
    add_index :projects, :contact_email, unique: true, where: "contact_email IS NOT NULL AND contact_email <> ''"
    add_index :projects, :formatted_id, unique: true

    create_table :tasks do |t|
      t.references :project, null: false, foreign_key: true
      t.citext :title, null: false
      t.string :formatted_id
      t.integer :status, null: false, default: 0
      t.jsonb :status_change_log, null: false, default: {}
      t.integer :position, null: false, default: 1
      t.integer :effort_points
      t.decimal :estimated_hours, precision: 8, scale: 2
      t.string :workstream
      t.string :deliverable_formats, array: true, null: false, default: []
      t.string :required_checks, array: true, null: false, default: []
      t.date :starts_on
      t.date :due_on
      t.datetime :reminder_at
      t.text :instructions
      t.citext :notification_email
      t.string :escalation_phone
      t.boolean :is_billable, null: false, default: true
      t.boolean :approval_required, null: false, default: false
      t.string :priority
      t.string :execution_mode
      t.string :label_color, default: "#16a34a"
      t.string :external_ticket
      t.string :support_window
      t.date :follow_up_on
      t.string :capture_source, default: "admin"
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}
      t.timestamps
    end
    add_index :tasks, [:project_id, :title], unique: true
    add_index :tasks, :notification_email, unique: true, where: "notification_email IS NOT NULL AND notification_email <> ''"
    add_index :tasks, :formatted_id, unique: true

    create_table :task_assignments do |t|
      t.references :task, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}
      t.timestamps
    end
    add_index :task_assignments, [:task_id, :user_id], unique: true

    create_table :profiles do |t|
      t.references :user, null: false, foreign_key: true, index: {unique: true}
      t.string :formatted_id
      t.string :job_title, null: false
      t.text :biography
      t.date :birth_date
      t.string :time_zone, default: "UTC"
      t.citext :alternate_email
      t.string :mobile_phone
      t.references :created_by, foreign_key: {to_table: :users}
      t.references :updated_by, foreign_key: {to_table: :users}
      t.timestamps
    end
    add_index :profiles, :alternate_email, unique: true, where: "alternate_email IS NOT NULL AND alternate_email <> ''"
    add_index :profiles, :formatted_id, unique: true
  end
end
