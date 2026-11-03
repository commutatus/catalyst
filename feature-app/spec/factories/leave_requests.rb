FactoryBot.define do
  factory :leave_request do
    association :user
    association :leave_type
    # A weekday, so the request has a working day whatever day the suite runs
    start_date do
      date = 1.week.from_now.to_date
      date += 1.day until date.on_weekday?
      date
    end
    end_date { start_date }
    duration_type { :one_day }
    reason { Faker::Lorem.sentence }

    trait :half_day do
      duration_type { :half_day }
      day_session { :first_half }
    end

    trait :multiple_days do
      duration_type { :multiple_days }
      end_date { start_date + 1.week }
    end
  end
end
