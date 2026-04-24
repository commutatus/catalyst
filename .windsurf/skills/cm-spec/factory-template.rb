# FactoryBot template
FactoryBot.define do
  factory :model_name do
    name { Faker::Name.name }
    is_active { true }
    last_login_at { Faker::Time.between(from: 2.days.ago, to: Time.now) }
    association :user
  end
end

# Fabricator template
Fabricator(:model_name) do
  name { Faker::Name.name }
  is_active { true }
  last_login_at { Faker::Time.between(from: 2.days.ago, to: Time.now) }
  user
end
