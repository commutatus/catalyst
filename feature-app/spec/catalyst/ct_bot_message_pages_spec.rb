require "rails_helper"

RSpec.describe "Catalyst AI message pages", type: :request do
  include Warden::Test::Helpers

  let(:ct_role) { FactoryBot.create(:ct_role, is_catalyst_ai_enabled: true) }
  let(:user) { FactoryBot.create(:user, ct_role:) }
  let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }
  let!(:message) do
    FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation,
      content: %(<strong>Done</strong><img src="https://outside.example/a.png"><a href="https://outside.example/b">Report</a>))
  end

  before do
    {"Catalyst::BotMessage" => %w[index show], "Catalyst::BotConversation" => %w[index show ct_bot_messages]}.each do |name, actions|
      actions.each do |action_name|
        Catalyst::Permission.find_or_initialize_by(ct_role_id: ct_role.id, ar_model_name: name, action_name:)
          .update!(scope_name: "all")
      end
    end
    login_as(user, scope: :user)
  end

  it "does not load images from other sites and shows where links go" do
    ["/catalyst/ct_bot_messages", "/catalyst/ct_bot_messages/#{message.id}",
      "/catalyst/ct_bot_conversations/#{conversation.id}/ct_bot_messages"].each do |path|
      get path

      expect(response).to have_http_status(:ok), path
      expect(response.body).to include("<strong>Done</strong>", "Report (outside.example)")
      expect(response.body).not_to include("outside.example/a.png")
      expect(response.body).to include('href="https://outside.example/b" target="_blank" rel="noopener noreferrer nofollow"')
    end
  end
end
