FactoryBot.define do
  factory :api_token do
    association :user
    name { Faker::Lorem.words(number: 2).join(' ').titleize }
    token_type { :pat }
    status { :live }
    expires_at { 30.days.from_now }
  end
end
