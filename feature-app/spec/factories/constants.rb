FactoryBot.define do
  factory :constant do
    name { Faker::Name.name }
    constant_type { "currency" }

    transient do
      override_position { nil }
    end

    after(:build) do |constant, evaluator|
      constant.position = evaluator.override_position if evaluator.override_position.present?
    end

    after(:create) do |constant, evaluator|
      constant.update_column(:position, evaluator.override_position) if evaluator.override_position.present?
    end

    trait :currency do
      constant_type { "currency" }
    end

    trait :country do
      constant_type { "country" }
    end

    trait :tag do
      constant_type { "tag" }
    end

    trait :category do
      constant_type { "category" }
    end

    trait :calendar_year do
      constant_type { "calendar_year" }
      name { Date.current.year.to_s }
    end

    trait :color do
      constant_type { "color" }
    end
  end
end
