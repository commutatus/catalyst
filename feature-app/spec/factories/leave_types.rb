FactoryBot.define do
  factory :leave_type do
    name { Faker::Lorem.unique.word.titleize }
    annual_quota { 20 }
    apply_before_days { 2 }
    status { :active }

    trait :compensatory do
      name { "Compensatory Leave" }
      annual_quota { nil }
      is_compensatory { true }
      expiry_days { 30 }
    end

    trait :carry_forward do
      is_carry_forward { true }
      maximum_carry_forward_quota { 5 }
    end
  end
end
