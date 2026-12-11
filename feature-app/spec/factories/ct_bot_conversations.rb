FactoryBot.define do
  factory :ct_bot_conversation, class: "Catalyst::BotConversation" do
    title { Faker::Lorem.sentence(word_count: 3) }
    association :user
    model do
      RubyLLM::ActiveRecord::Model.find_or_create_by!(provider: "openrouter", model_id: "deepseek/deepseek-v4.1-flash") do |record|
        record.name = "deepseek-v4.1-flash"
      end
    end
  end
end
