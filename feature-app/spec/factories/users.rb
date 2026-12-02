FactoryBot.define do
  factory :user do
    association :ct_role
    first_name { Faker::Name.first_name }
    last_name { Faker::Name.last_name }
    email { Faker::Internet.email }
  end

  factory :admin_user, parent: :user do
    association :ct_role, :with_full_permissions
  end
end
