FactoryBot.define do
  factory :user do
    first_name { Faker::Name.first_name }
    last_name { Faker::Name.last_name }
    email { Faker::Internet.email }
    cm_role
  end

  factory :admin_user, parent: :user do
    cm_role { ::CmRole.find_by(name: 'Admin') }
  end
end
