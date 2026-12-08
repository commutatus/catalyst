class AddRenewalDateToDemoForm < ActiveRecord::Migration[8.1]
  def change
    add_column :demo_forms, :renewal_date, :date
  end
end
