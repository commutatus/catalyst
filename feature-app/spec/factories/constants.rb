FactoryBot.define do
  factory :constant do
    name { Faker::Name.name }
    constant_type { 'currency' }
    sequence :position

    transient do
      override_position { nil }
    end

    after(:build) do |constant, evaluator|
      if evaluator.override_position.present?
        constant.position = evaluator.override_position
      end
    end

    after(:create) do |constant, evaluator|
      if evaluator.override_position.present?
        constant.update_column(:position, evaluator.override_position)
      end
    end

    trait :currency do
      constant_type { 'currency' }
    end

    trait :country do
      constant_type { 'country' }
    end

    trait :tag do
      constant_type { 'tag' }
    end

    trait :category do
      constant_type { 'category' }
    end
  end
end
