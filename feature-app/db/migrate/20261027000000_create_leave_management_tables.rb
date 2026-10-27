class CreateLeaveManagementTables < ActiveRecord::Migration[8.1]
  def change
    create_table :leave_types do |t|
      t.string :name, null: false
      t.integer :annual_quota
      t.integer :apply_before_days
      t.boolean :is_carry_forward, default: false, null: false
      t.integer :maximum_carry_forward_quota
      t.integer :status, default: 0, null: false
      t.boolean :is_compensatory, default: false, null: false
      t.integer :expiry_days
      t.timestamps
    end

    create_table :holidays do |t|
      t.string :name, null: false
      t.date :date, null: false
      t.timestamps
    end
    add_index :holidays, :date, unique: true

    create_table :leave_requests do |t|
      t.date :start_date, null: false
      t.date :end_date, null: false
      t.integer :day_session
      t.integer :duration_type, null: false
      t.text :reason, null: false
      t.integer :status, default: 0, null: false
      t.jsonb :status_change_log, default: {}, null: false
      t.references :leave_type, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end

    create_table :employee_leave_balances do |t|
      t.references :user, null: false, foreign_key: true
      t.references :leave_type, null: false, foreign_key: true
      t.references :calendar_year, foreign_key: {to_table: :constants}
      t.decimal :total_credited, precision: 6, scale: 1, default: 0, null: false
      t.timestamps
    end
    add_index :employee_leave_balances, %i[user_id leave_type_id calendar_year_id],
      unique: true, name: "idx_user_leave_type_calendar_year"

    create_table :compensatory_leave_credits do |t|
      t.date :earned_on, null: false
      t.date :expires_on
      t.decimal :credit_value, precision: 2, scale: 1, null: false
      t.text :reason, null: false
      t.integer :status, default: 0, null: false
      t.jsonb :status_change_log, default: {}, null: false
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
  end
end
