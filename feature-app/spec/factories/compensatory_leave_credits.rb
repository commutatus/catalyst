FactoryBot.define do
  factory :compensatory_leave_credit do
    association :user
    earned_on { 1.week.ago.to_date }
    expires_on { 30.days.from_now.to_date }
    credit_value { 1.0 }
    reason { Faker::Lorem.sentence }
  end
end
