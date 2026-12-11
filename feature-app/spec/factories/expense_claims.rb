FactoryBot.define do
  factory :expense_claim do
    title { Faker::Commerce.product_name }
    amount { 120.5 }
    association :user

    trait :submitted do
      status { :submitted }
      submitted_at { 1.day.ago }
    end

    trait :approved do
      status { :approved }
      submitted_at { 2.days.ago }
    end
  end
end
