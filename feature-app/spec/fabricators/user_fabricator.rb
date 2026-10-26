Fabricator(:user) do
  first_name { Faker::Name.first_name }
  last_name { Faker::Name.last_name }
  email { Faker::Internet.email }
  cm_role { CmRole.first || Fabricate(:cm_role) }
end
