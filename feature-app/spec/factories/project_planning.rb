FactoryBot.define do
  factory :project do
    sequence(:name) { |number| "Platform launch #{number}" }
    budget_amount { 25000 }
    team_capacity { 5 }
    starts_on { Date.current }
    ends_on { Date.current + 30.days }
  end

  factory :task do
    association :project
    sequence(:title) { |number| "Delivery milestone #{number}" }
    estimated_hours { 8 }
    effort_points { 3 }
    starts_on { Date.current }
    due_on { Date.current + 7.days }
  end

  factory :task_assignment do
    association :task
    association :user
  end

  factory :profile do
    association :user
    job_title { "Product engineer" }
    birth_date { 30.years.ago.to_date }
    time_zone { "UTC" }
  end
end
