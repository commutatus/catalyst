FactoryBot.define do
  factory :blog_category do
    name { Faker::Lorem.unique.words(number: 2).join(" ").titleize }
  end
end
