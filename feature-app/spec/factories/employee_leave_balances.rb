FactoryBot.define do
  factory :employee_leave_balance do
    association :user
    association :leave_type
    calendar_year { Constant.find_or_create_by!(name: Date.current.year.to_s, constant_type: :calendar_year) }
    total_credited { 20 }
  end
end
