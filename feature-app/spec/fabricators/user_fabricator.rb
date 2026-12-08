Fabricator(:user) do
  first_name { Faker::Name.first_name }
  last_name { Faker::Name.last_name }
  email { Faker::Internet.email }
  ct_role { Catalyst::Role.first || Fabricate(:ct_role) }
end
