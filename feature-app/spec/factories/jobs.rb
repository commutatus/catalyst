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
    is_required { true }

    trait :optional do
      is_required { false }
    end
  end

  factory :job_application do
    association :job
    association :user
  end
end
