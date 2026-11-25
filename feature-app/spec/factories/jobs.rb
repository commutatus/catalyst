FactoryBot.define do
  factory :job do
    title { Faker::Job.title }
    description { Faker::Lorem.paragraph }
    status { :open }

    trait :draft do
      status { :draft }
    end

    trait :closed do
      status { :closed }
    end
  end

  factory :job_question do
    association :job
    question { "#{Faker::Lorem.sentence}?" }
    question_type { "text" }
    is_required { true }

    trait :optional do
      is_required { false }
    end

    trait :rating do
      question_type { "rating" }
      rating_scale { 5 }
    end
  end

  factory :job_application do
    association :job
    association :user
  end
end
