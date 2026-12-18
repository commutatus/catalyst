require "rails_helper"

RSpec.describe "Chat widget", type: :request do
  include Warden::Test::Helpers

  let(:ct_role) { FactoryBot.create(:ct_role, is_catalyst_ai_enabled: true) }
  let(:user) { FactoryBot.create(:user, ct_role:) }
  let!(:conversation) { FactoryBot.create(:ct_bot_conversation, user:, title: "Refund help") }

  before do
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
    login_as(user, scope: :user)
  end

  describe "GET /catalyst/bot_conversations" do
    it "renders the signed-in user's conversation history" do
      FactoryBot.create(:ct_bot_conversation, title: "Other user chat")

      get "/catalyst/bot_conversations"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Chats")
      expect(response.body).to include("Refund help")
      expect(response.body).not_to include("Other user chat")
    end

    it "renders the empty state when there are no conversations" do
      conversation.destroy!

      get "/catalyst/bot_conversations"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No conversations yet")
    end
  end

  describe "GET /catalyst/bot_conversations/new" do
    it "renders the composer with the greeting message" do
      get "/catalyst/bot_conversations/new"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("New Chat")
      expect(response.body).to include(Catalyst::BotConversation.greeting)
    end
  end

  describe "GET /catalyst/bot_conversations/:id" do
    before do
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation, content: "I need a refund")
    end

    it "renders the conversation with its messages" do
      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Refund help")
      expect(response.body).to include("I need a refund")
    end

    it "shows a waiting indicator while the latest user message awaits a reply" do
      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include('id="chat_widget_waiting"')
    end

    it "hides finished assistant messages that have no text" do
      blank = FactoryBot.create(:ct_bot_message, :pending_reply, ct_bot_conversation: conversation)
      blank.update!(finish_reason: "tool_calls")

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).not_to include(ActionView::RecordIdentifier.dom_id(blank))
      expect(response.body).not_to include('id="chat_widget_waiting"')
    end

    it "renders messages oldest first" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation, content: "Here is your answer")

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body.index("I need a refund")).to be < response.body.index("Here is your answer")
    end

    it "renders the shared loading component for older message pages" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation, content: "Reply")
      10.times do
        FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation, artifact_reply: true)
        FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation, content: "Reply")
      end

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include("chat_widget_messages_page_2")
      expect(response.body).to include("ct-loading")
    end

    it "opens the app's own links in a new tab" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation,
        content: %(<a href="/catalyst/posts/1">View post</a>))

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include('href="/catalyst/posts/1" target="_blank" rel="noopener noreferrer nofollow"')
    end

    it "does not load images from other sites and shows where links go in replies saved earlier" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation,
        content: %(<img src="https://outside.example/a.png"><a href="https://outside.example/b">Report</a>))

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include("Report (outside.example)")
      expect(response.body).not_to include("outside.example/a.png")
      expect(response.body).to include('href="https://outside.example/b" target="_blank" rel="noopener noreferrer nofollow"')
    end

    it "shows the app's own images and filters user messages the same way" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation,
        content: %(<p>Chart</p><img src="/rails/active_storage/blobs/1/own.png">))
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation,
        content: %(<img src="https://outside.example/a.png"><a href="https://outside.example/b">Report</a>))

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include('src="/rails/active_storage/blobs/1/own.png"', "Report (outside.example)")
      expect(response.body).not_to include("outside.example/a.png")
    end

    it "drops markup outside the message allowlist" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation,
        content: %(<p>Hi</p><form action="https://outside.example"><input name="q"></form>))

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include("<p>Hi</p>")
      expect(response.body).not_to include('action="https://outside.example"')
    end

    it "renders an open confirmation card with the tool call fields" do
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message)

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include("Create Demo Form")
      expect(response.body).to include("Bot Form")
      expect(response.body).to include('value="confirm"', 'value="cancel"')
      expect(response.body).to include('data-state="open"')
    end

    it "renders a cancelled confirmation card without actions after the user cancels" do
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      artifact = FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message)
      artifact.decide!(false)

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).not_to include('value="confirm"', 'value="cancel"')
      expect(response.body).to include("Cancelled")
      expect(response.body).to include('data-state="cancelled"')
    end

    it "renders a confirmed confirmation card without actions after the user confirms" do
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      artifact = FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message)
      artifact.decide!(true)

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).not_to include('value="confirm"', 'value="cancel"')
      expect(response.body).to include("Confirmed")
      expect(response.body).to include('data-state="confirmed"')
    end

    it "loads permissions when reopening a confirmed card containing associated records" do
      Catalyst::Permission.find_or_create_by!(ct_role_id: ct_role.id, ar_model_name: "User", action_name: "show", scope_name: "all")
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message,
        closed_at: Time.current, response: {"approved" => true},
        payload: {"tool_calls" => [{"name" => "demo_form_create", "arguments" => {"name" => "Bot Form", "user_id" => user.id}}]})
      Catalyst::Current.user_permissions = nil

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-state="confirmed"')
      expect(Nokogiri::HTML.fragment(response.body).at_css(".chat-widget__confirmation-fields").text).to include(user.full_name)
    end

    it "does not expose associated record names when show permission is absent" do
      associated_user = FactoryBot.create(:user, first_name: "Hidden", last_name: "Association")
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message,
        payload: {"tool_calls" => [{"name" => "demo_form_create", "arguments" => {"user_id" => associated_user.id}}]})
      Catalyst::Current.user_permissions = nil

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Unavailable record")
      expect(response.body).not_to include(associated_user.full_name)
    end

    it "renders a single question card without steps" do
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      FactoryBot.create(:ct_bot_artifact, ct_bot_message: bot_message)

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include('name="answers[0][selected][]"', 'value="Option A"', "Continue")
      expect(response.body).not_to include("chat-widget__question-progress", "Submit answers")
    end

    it "renders a stepped card with one step per question" do
      bot_message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message)

      get "/catalyst/bot_conversations/#{conversation.id}"

      expect(response.body).to include("chat-widget__question-progress", "1 of 2", "Next", "Submit answers")
      expect(response.body).to include("Which option do you prefer?", "What should the form be called?")
      expect(response.body).to include('name="answers[0][selected][]"', 'name="answers[1][text]"')
      expect(response.body).not_to include('name="answers[1][selected][]"')
    end

    it "returns 404 for another user's conversation" do
      other_conversation = FactoryBot.create(:ct_bot_conversation)

      get "/catalyst/bot_conversations/#{other_conversation.id}"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /catalyst/bot_conversations" do
    it "creates a conversation with the greeting and the first user message" do
      expect do
        post "/catalyst/bot_conversations", params: {ct_bot_message: {content: "I need a refund"}}
      end.to change(Catalyst::BotConversation, :count).by(1)

      new_conversation = Catalyst::BotConversation.order(:id).last
      expect(new_conversation.user).to eq(user)
      expect(new_conversation.title).to eq("I need a refund")

      messages = new_conversation.ct_bot_messages.order(:id)
      expect(messages.first).to have_attributes(role: "system", status: "success")
      expect(messages.second).to have_attributes(role: "assistant", status: "success")
      expect(messages.second.content.to_plain_text).to include(Catalyst::BotConversation.greeting)
      expect(messages.third).to have_attributes(role: "user", status: "success")
      expect(messages.third.content.to_plain_text).to include("I need a refund")

      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/catalyst/bot_conversations/#{new_conversation.id}")
    end

    it "queues the reply job for the first user message" do
      post "/catalyst/bot_conversations", params: {ct_bot_message: {content: "I need a refund"}}

      new_conversation = Catalyst::BotConversation.order(:id).last
      expect(Catalyst::BotReplyJob).to have_received(:perform_later).with(new_conversation.id)
    end

    it "uses the attached file name as the title when there is no content" do
      file = Rack::Test::UploadedFile.new(Rails.root.join("spec/support/fixtures/download.txt"), "text/plain")

      expect do
        post "/catalyst/bot_conversations", params: {ct_bot_message: {attachments: [file]}}
      end.to change(Catalyst::BotConversation, :count).by(1)

      expect(Catalyst::BotConversation.order(:id).last.title).to eq("download.txt")
    end

    it "uses the blob file name as the title when files arrive as signed ids" do
      blob = ActiveStorage::Blob.create_and_upload!(
        io: File.open(Rails.root.join("spec/support/fixtures/download.txt")),
        filename: "download.txt",
        content_type: "text/plain"
      )

      expect do
        post "/catalyst/bot_conversations", params: {ct_bot_message: {attachments: [blob.signed_id]}}
      end.to change(Catalyst::BotConversation, :count).by(1)

      expect(Catalyst::BotConversation.order(:id).last.title).to eq("download.txt")
    end

    it "shows the chat again without creating anything when the first message is invalid" do
      expect do
        post "/catalyst/bot_conversations", params: {ct_bot_message: {content: ""}}
      end.not_to change(Catalyst::BotConversation, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("New Chat", "Content can&#39;t be blank")
    end
  end

  describe "PATCH /catalyst/bot_conversations/:id/read" do
    let!(:unread_message) do
      FactoryBot.create(:ct_bot_message, :unread, ct_bot_conversation: conversation)
    end

    it "marks all unread messages in the conversation as read" do
      expect(Catalyst::CtBotUnreadChannel).to receive(:broadcast_count).with(user.id)

      patch "/catalyst/bot_conversations/#{conversation.id}/read"

      expect(response).to have_http_status(:no_content)
      expect(unread_message.reload.read).to be(true)
    end

    it "returns 404 for another user's conversation" do
      other_conversation = FactoryBot.create(:ct_bot_conversation)

      patch "/catalyst/bot_conversations/#{other_conversation.id}/read"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /catalyst/bot_conversations/:conversation_id/messages" do
    it "creates a user message and queues the bot reply" do
      expect do
        post "/catalyst/bot_conversations/#{conversation.id}/messages",
          params: {ct_bot_message: {content: "Hello"}}
      end.to change { conversation.ct_bot_messages.count }.by(1)

      user_message = conversation.ct_bot_messages.where(role: :user).last
      expect(user_message).to have_attributes(role: "user", status: "success")
      expect(Catalyst::BotReplyJob).to have_received(:perform_later).with(conversation.id)
      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/catalyst/bot_conversations/#{conversation.id}")
    end

    it "returns 404 for another user's conversation" do
      other_conversation = FactoryBot.create(:ct_bot_conversation)

      post "/catalyst/bot_conversations/#{other_conversation.id}/messages",
        params: {ct_bot_message: {content: "Hello"}}

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "rejected messages" do
    it "shows the reason and keeps the typed text" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation, content: "Earlier reply")
      text = "a" * (Catalyst::BotUsageLimits[:message_length] + 1)

      expect do
        post "/catalyst/bot_conversations/#{conversation.id}/messages", params: {ct_bot_message: {content: text}}
      end.not_to change(Catalyst::BotMessage, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Earlier reply", "Content is too long (maximum is 20000 characters)", text)
    end
  end

  describe "POST /catalyst/bot_conversations/:conversation_id/artifacts/:id/answer" do
    let(:bot_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }
    let!(:artifact) { FactoryBot.create(:ct_bot_artifact, ct_bot_message: bot_message) }
    let(:answer_url) { "/catalyst/bot_conversations/#{conversation.id}/artifacts/#{artifact.id}/answer" }

    it "records the selected option, closes the question and posts it as a user message" do
      post answer_url, params: {answers: {"0" => {selected: ["Option A"]}}}

      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/catalyst/bot_conversations/#{conversation.id}")
      expect(artifact.reload).not_to be_open
      expect(artifact.response["answers"]).to eq([{"question_id" => artifact.questions[0]["id"], "selected" => ["Option A"]}])
      answer_message = conversation.ct_bot_messages.where(role: :user).last
      expect(answer_message.content.to_plain_text).to eq("Option A")
    end

    it "records a typed answer for a text question" do
      text_artifact = FactoryBot.create(:ct_bot_artifact, :text, ct_bot_message: bot_message)

      post "/catalyst/bot_conversations/#{conversation.id}/artifacts/#{text_artifact.id}/answer",
        params: {answers: {"0" => {text: "Leave form"}}}

      expect(text_artifact.reload.response["answers"])
        .to eq([{"question_id" => text_artifact.questions[0]["id"], "text" => "Leave form"}])
      expect(conversation.ct_bot_messages.where(role: :user).last.content.to_plain_text).to eq("Leave form")
    end

    it "records every answer of a multi-question artifact in one user message" do
      multi = FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message)

      post "/catalyst/bot_conversations/#{conversation.id}/artifacts/#{multi.id}/answer",
        params: {answers: {"0" => {selected: ["Option B"], text: ""}, "1" => {text: "Leave form"}}}

      first_id, second_id = multi.questions.pluck("id")
      expect(multi.reload.response["answers"]).to eq([
        {"question_id" => first_id, "selected" => ["Option B"]},
        {"question_id" => second_id, "text" => "Leave form"}
      ])
      expect(conversation.ct_bot_messages.where(role: :user).sole.content.to_plain_text)
        .to eq("Which option do you prefer? — Option B\nWhat should the form be called? — Leave form")
    end

    it "keeps a multi-question artifact open when a question is unanswered" do
      multi = FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message)

      post "/catalyst/bot_conversations/#{conversation.id}/artifacts/#{multi.id}/answer",
        params: {answers: {"0" => {selected: ["Option B"]}}}

      expect(response).to have_http_status(:see_other)
      expect(multi.reload).to be_open
      expect(conversation.ct_bot_messages.where(role: :user)).to be_empty
    end

    it "submits while an optional question is left unanswered" do
      mixed = FactoryBot.create(:ct_bot_artifact, :mixed_requirement, ct_bot_message: bot_message)

      post "/catalyst/bot_conversations/#{conversation.id}/artifacts/#{mixed.id}/answer",
        params: {answers: {"0" => {selected: ["Option B"]}, "1" => {text: ""}}}

      expect(mixed.reload).not_to be_open
      expect(mixed.response["answers"])
        .to eq([{"question_id" => mixed.questions[0]["id"], "selected" => ["Option B"]}])
      expect(conversation.ct_bot_messages.where(role: :user).sole.content.to_plain_text)
        .to eq("Which option do you prefer? — Option B\nAny extra notes? — Skipped")
    end

    it "keeps the question open and posts no message for an unknown option" do
      post answer_url, params: {answers: {"0" => {selected: ["Not an option"]}}}

      expect(response).to have_http_status(:see_other)
      expect(artifact.reload).to be_open
      expect(conversation.ct_bot_messages.where(role: :user)).to be_empty
    end

    it "returns 404 for an artifact in another user's conversation" do
      other_conversation = FactoryBot.create(:ct_bot_conversation)

      post answer_url.gsub(conversation.id.to_s, other_conversation.id.to_s), params: {answers: {"0" => {selected: ["Option A"]}}}

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /catalyst/bot_conversations/:conversation_id/artifacts/:id/confirm" do
    let(:bot_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }
    let!(:artifact) { FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message) }
    let(:confirm_url) { "/catalyst/bot_conversations/#{conversation.id}/artifacts/#{artifact.id}/confirm" }

    it "records the confirmation and posts it as a user message" do
      post confirm_url, params: {decision: "confirm"}

      expect(response).to have_http_status(:see_other)
      expect(response.location).to end_with("/catalyst/bot_conversations/#{conversation.id}")
      expect(artifact.reload).to be_approved
      expect(conversation.ct_bot_messages.where(role: :user).last.content.to_plain_text).to eq("Confirmed")
    end

    it "records a cancellation" do
      post confirm_url, params: {decision: "cancel"}

      expect(artifact.reload).not_to be_open
      expect(artifact.response["approved"]).to be(false)
    end

    it "needs a decision for each write when there are several" do
      calls = %w[call_1 call_2].map { |id| {"id" => id, "name" => "demo_form_create", "arguments" => {}} }
      artifact.update!(payload: {"tool_calls" => calls})

      get "/catalyst/bot_conversations/#{conversation.id}"
      expect(response.body).to include('name="decisions[call_1]"', 'name="decisions[call_2]"')

      post confirm_url, params: {decision: "confirm"}
      expect(artifact.reload).to be_open

      post confirm_url, params: {decision: "confirm", decisions: {call_1: "confirm"}}
      expect(artifact.reload).to be_open

      post confirm_url, params: {decision: "confirm", decisions: {call_1: "confirm", call_2: "cancel"}}
      expect(artifact.reload.response["approved_tool_call_ids"]).to eq(["call_1"])
    end

    it "ignores an unknown decision" do
      post confirm_url, params: {decision: "maybe"}

      expect(response).to have_http_status(:see_other)
      expect(artifact.reload).to be_open
      expect(conversation.ct_bot_messages.where(role: :user)).to be_empty
    end

    it "returns 404 for an artifact in another user's conversation" do
      other_conversation = FactoryBot.create(:ct_bot_conversation)

      post confirm_url.gsub(conversation.id.to_s, other_conversation.id.to_s), params: {decision: "confirm"}

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "transcription linking" do
    before do
      allow(Catalyst::BotTranscriptionJob).to receive(:perform_later)
    end

    let!(:transcription) { FactoryBot.create(:ct_bot_transcription, user:, ct_bot_conversation: conversation) }

    it "links an unlinked transcription to a message created in a conversation" do
      post "/catalyst/bot_conversations/#{conversation.id}/messages",
        params: {ct_bot_message: {content: "hello", ct_bot_transcription_ids: [transcription.id]}}

      message = conversation.ct_bot_messages.user.last
      expect(transcription.reload.ct_bot_message_id).to eq(message.id)
      expect(transcription.ct_bot_conversation_id).to eq(conversation.id)
    end

    it "links an unlinked transcription to the message when a conversation is created" do
      transcription.update!(ct_bot_conversation: nil)

      post "/catalyst/bot_conversations",
        params: {ct_bot_message: {content: "hello", ct_bot_transcription_ids: [transcription.id]}}

      new_conversation = Catalyst::BotConversation.order(:id).last
      message = new_conversation.ct_bot_messages.user.last
      expect(transcription.reload.ct_bot_message_id).to eq(message.id)
      expect(transcription.ct_bot_conversation_id).to eq(new_conversation.id)
    end

    it "does not link a transcription that is already linked to a message" do
      message = FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)
      transcription.update!(ct_bot_message: message)

      post "/catalyst/bot_conversations/#{conversation.id}/messages",
        params: {ct_bot_message: {content: "hello", ct_bot_transcription_ids: [transcription.id]}}

      expect(transcription.reload.ct_bot_message_id).to eq(message.id)
    end

    it "does not link another user's transcription" do
      other = FactoryBot.create(:ct_bot_transcription, ct_bot_conversation: conversation)

      post "/catalyst/bot_conversations/#{conversation.id}/messages",
        params: {ct_bot_message: {content: "hello", ct_bot_transcription_ids: [other.id]}}

      expect(other.reload.ct_bot_message_id).to be_nil
    end
  end

  context "when Catalyst AI is disabled for the user's role" do
    let(:user) { FactoryBot.create(:user) }

    it "returns 404 for the chat widget endpoints" do
      get "/catalyst/bot_conversations"
      expect(response).to have_http_status(:not_found)

      get "/catalyst/bot_conversations/new"
      expect(response).to have_http_status(:not_found)

      get "/catalyst/bot_conversations/#{conversation.id}"
      expect(response).to have_http_status(:not_found)

      patch "/catalyst/bot_conversations/#{conversation.id}/read"
      expect(response).to have_http_status(:not_found)

      post "/catalyst/bot_conversations/#{conversation.id}/messages", params: {ct_bot_message: {content: "Hello"}}
      expect(response).to have_http_status(:not_found)
    end
  end

  context "when the user is not signed in" do
    before do
      logout(:user)
    end

    it "redirects to the sign-in page" do
      get "/catalyst/bot_conversations"

      expect(response).to have_http_status(:found)
      expect(response.location).to end_with(new_user_session_path)
    end
  end
end
