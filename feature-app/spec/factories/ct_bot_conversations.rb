FactoryBot.define do
  factory :ct_bot_conversation do
    title { Faker::Lorem.sentence(word_count: 3) }
    association :user
  end
end
