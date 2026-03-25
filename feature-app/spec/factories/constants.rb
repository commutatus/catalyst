FactoryBot.define do
  factory :constant do
    name { Faker::Name.name }
    constant_type { 'currency' }
    position { rand(1..100) }

    transient do
      override_position { nil }
    end

    after(:build) do |constant, evaluator|
      if evaluator.override_position.present?
        constant.position = evaluator.override_position
      end
    end
  end
end
