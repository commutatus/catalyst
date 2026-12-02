FactoryBot.define do
  factory :ct_bot_conversation, class: "Catalyst::BotConversation" do
    title { Faker::Lorem.sentence(word_count: 3) }
    association :user
    model do
      RubyLLM::ActiveRecord::Model.find_or_create_by!(provider: "openrouter", model_id: "openai/gpt-5.6-sol") do |record|
        record.name = "gpt-5.6-sol"
      end
    end
  end
end
