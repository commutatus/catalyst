Fabricator(:demo_form) do
  name { Faker::Name.name }
  age { Faker::Number.between(from: 18, to: 100) }
  price { Faker::Number.decimal(l_digits: 2) }
  description { Faker::Lorem.paragraph }
  is_active true
  is_featured false
  birth_date { Faker::Date.birthday(min_age: 18, max_age: 100) }
  last_login_at { Faker::Time.between(from: 2.days.ago, to: Time.now) }
  form_url { Faker::Internet.url }
  email { Faker::Internet.email }
  phone { Faker::PhoneNumber.phone_number }
  theme_color { Faker::Color.hex_color }
  preference { %w[option_1 option_2 option_3].sample }
  user
  currency_id { Constant.currency.all.sample&.id }
  tag_ids { Constant.tag.all.sample(3).map(&:id) }
  category_ids { Constant.category.all.sample(2).map(&:id) }
end
