require "rails_helper"

RSpec.describe "Chat widget button conversion", type: :request do
  include Warden::Test::Helpers

  let(:ct_role) { FactoryBot.create(:ct_role, is_catalyst_ai_enabled: true) }
  let(:user) { FactoryBot.create(:user, ct_role:) }
  let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }
  let(:bot_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }

  before do
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
    login_as(user, scope: :user)
  end

  it "renders the widget toggle through the button component" do
    admin = FactoryBot.create(:admin_user)
    admin.ct_role.update!(is_catalyst_ai_enabled: true)
    login_as(admin, scope: :user)

    get "/catalyst/demo_forms"

    expect(response.body).to include(
      'class="chat-widget__toggle"',
      'data-action="click-&gt;chat-widget#toggle"',
      'data-chat-widget-target="toggle tooltip"',
      'aria-label="Toggle chat"'
    )
  end

  it "renders a single-question card with a visible Continue submit" do
    FactoryBot.create(:ct_bot_artifact, ct_bot_message: bot_message)

    get "/catalyst/bot_conversations/#{conversation.id}"

    continue_button = response.body[/<button[^>]*chat-widget__option-submit[^>]*>/]
    expect(continue_button).to be_present
    expect(continue_button).not_to match(/\shidden[=\s>]/)
    expect(continue_button).to include('type="submit"')
  end

  it "renders stepped controls with hidden Back and Submit" do
    FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message)

    get "/catalyst/bot_conversations/#{conversation.id}"

    expect(response.body).to include('hidden="hidden"')
    expect(response.body).to include('data-index="0"', 'data-index="1"')
    expect(response.body).to include('data-chat-question-target="back"')
  end

  it "renders confirmation decisions as submit buttons with name and value" do
    FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message)

    get "/catalyst/bot_conversations/#{conversation.id}"

    expect(response.body).to include(
      'name="decision" value="cancel"', 'name="decision" value="confirm"',
      'class="chat-widget__option-cancel"', 'class="chat-widget__option-submit"'
    )
  end

  it "renders the composer send button as a submit" do
    get "/catalyst/bot_conversations/#{conversation.id}"

    expect(response.body).to include(
      'class="chat-widget__send"', 'type="submit"',
      'data-chat-widget-target="submit tooltip"', 'aria-label="Send message"'
    )
  end
end
