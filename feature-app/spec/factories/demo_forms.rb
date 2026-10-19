FactoryBot.define do
  factory :demo_form do
    name { Faker::Name.name }
    age { Faker::Number.between(from: 18, to: 100) }
    price { Faker::Number.decimal(l_digits: 2) }
    description { Faker::Lorem.paragraph }
    is_active { true }
    is_featured { false }
    birth_date { Faker::Date.birthday(min_age: 18, max_age: 100) }
    last_login_at { Faker::Time.between(from: 2.days.ago, to: Time.now) }
    form_url { Faker::Internet.url }
    email { Faker::Internet.email }
    phone { Faker::PhoneNumber.phone_number }
    theme_color { Faker::Color.hex_color }
    preference { Faker::Lorem.word }
    association :user
    currency_id { Constant.currency.all.sample&.id }

    trait :published do
      status { :published }
    end

    trait :rejected do
      status { :rejected }
    end

    trait :archived do
      status { :archived }
    end

    trait :with_tags do
      after(:create) do |demo_form|
        demo_form.tag_ids = Constant.tag.all.sample(3).map(&:id)
      end
    end

    trait :with_categories do
      after(:create) do |demo_form|
        demo_form.category_ids = Constant.category.all.sample(2).map(&:id)
      end
    end

    trait :with_content do
      after(:create) do |demo_form|
        demo_form.create_content(body: Faker::Lorem.paragraph)
      end
    end

    trait :with_image do
      after(:create) do |demo_form|
        demo_form.image.attach(io: File.open(Rails.root.join('spec', 'support', 'fixtures', 'Image1.jpg')),
                               filename: 'image1.jpg',
                               content_type: 'image/jpeg')
      end
    end

    trait :with_documents do
      after(:create) do |demo_form|
        demo_form.documents.attach([
                                     {
                                       io: File.open(Rails.root.join('spec', 'support', 'fixtures', 'download.txt')),
                                       filename: 'download.txt',
                                       content_type: 'text/plain'
                                     },
                                     {
                                       io: File.open(Rails.root.join('spec', 'support', 'fixtures', 'sample.pdf')),
                                       filename: 'sample.pdf',
                                       content_type: 'application/pdf'
                                     }
                                   ])
      end
    end

    factory :complete_demo_form, parent: :demo_form do
      with_tags
      with_categories
      with_content
    end

    factory :user_form, parent: :demo_form, class: 'UserForm' do
      association :user
    end

    factory :demo_form_default, parent: :demo_form, class: 'DemoFormDefault' do
      association :user
    end

    factory :demo_form_default_filter_with, parent: :demo_form, class: 'DemoFormDefaultFilterWith' do
      association :user
    end
  end
end
