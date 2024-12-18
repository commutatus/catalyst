FactoryBot.define do
  factory :article do
    title { Faker::Lorem.sentence }
    content { Faker::Lorem.paragraph }
    published { [true, false].sample }
    readed { ['yes', 'no'].sample }
    reviewed { [true, false].sample }
    published_at { Faker::Date.backward(days: 30) }
    category { [:news, :blog, :tutorial, :review].sample }


    after(:create) do |article|
      article.image.attach(io: File.open(Rails.root.join('spec', 'factories', 'files', 'sample_image.png')), filename: 'sample_image.png', content_type: 'image/png')
      article.docs.attach(io: File.open(Rails.root.join('spec', 'factories', 'files', 'sample_file_1.pdf')), filename: 'sample_file_1.pdf', content_type: 'application/pdf')
      article.docs.attach(io: File.open(Rails.root.join('spec', 'factories', 'files', 'sample_file_2.pdf')), filename: 'sample_file_2.pdf', content_type: 'application/pdf')
    end
  end
end