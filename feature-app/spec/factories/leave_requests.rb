FactoryBot.define do
  factory :leave_request do
    association :user
    association :leave_type
    start_date { 1.week.from_now.to_date }
    end_date { start_date }
    duration_type { :one_day }
    reason { Faker::Lorem.sentence }

    trait :half_day do
      duration_type { :half_day }
      day_session { :first_half }
    end

    trait :multiple_days do
      duration_type { :multiple_days }
      start_date { 1.week.from_now.to_date }
      end_date { 2.weeks.from_now.to_date }
    end
  end
end
