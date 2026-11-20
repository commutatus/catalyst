class AddBudgetCentsToDemoForms < ActiveRecord::Migration[8.1]
  def change
    add_column :demo_forms, :budget_cents, :bigint
  end
end
