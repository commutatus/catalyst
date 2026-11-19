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

    # Creating a request needs leave credited for each year it covers; tests that need a
    # specific balance create it first and this leaves it alone.
    before(:create) do |leave_request|
      next if leave_request.leave_type.is_compensatory?

      (leave_request.start_date.year..leave_request.end_date.year).each do |year|
        calendar_year = Constant.find_or_create_by!(name: year.to_s, constant_type: :calendar_year)
        next if EmployeeLeaveBalance.exists?(user: leave_request.user, leave_type: leave_request.leave_type, calendar_year:)

        FactoryBot.create(:employee_leave_balance, user: leave_request.user, leave_type: leave_request.leave_type, calendar_year:)
      end
    end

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
