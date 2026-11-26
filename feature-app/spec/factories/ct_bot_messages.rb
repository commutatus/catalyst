FactoryBot.define do
  factory :ct_bot_message, class: "Catalyst::BotMessage" do
    association :ct_bot_conversation
    role { :assistant }
    status { :success }
    content { Faker::Lorem.sentence }
    read { true }

    trait :from_user do
      role { :user }
    end

    trait :pending_reply do
      role { :assistant }
      status { :pending }
      content { nil }
    end

    trait :unread do
      read { false }
    end
  end
end
