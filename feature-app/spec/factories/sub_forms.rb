FactoryBot.define do
  factory :sub_form do
    name { Faker::Name.name }
    association :demo_form

    trait :with_attachment do
      after(:create) do |sub_form|
        sub_form.attachment.attach(io: File.open(Rails.root.join("spec", "support", "fixtures", "Image1.jpg")),
                                   filename: "image1.jpg",
                                   content_type: "image/jpeg")
      end
    end
  end
end
