FactoryBot.define do
  factory :holiday do
    name { Faker::Lorem.unique.word.titleize }
    date { Date.current + 14.days }
  end
end
