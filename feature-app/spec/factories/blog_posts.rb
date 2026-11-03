FactoryBot.define do
  factory :blog_post do
    title { Faker::Lorem.unique.sentence(word_count: 3) }
    description { Faker::Lorem.paragraph }
    status { :draft }
    association :user
    association :blog_category

    trait :published do
      status { :published }
      published_at { 1.day.ago }
    end

    trait :archived do
      status { :archived }
      archived_at { 1.day.ago }
    end

    trait :featured do
      is_featured { true }
    end
  end
end
