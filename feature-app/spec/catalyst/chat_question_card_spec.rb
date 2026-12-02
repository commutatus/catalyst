require "rails_helper"

RSpec.describe "Chat question card", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }
  let(:bot_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }
  let!(:artifact) { FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message) }

  before do
    user.ct_role.update!(is_catalyst_ai_enabled: true)
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
    login_as(user)
    visit "/catalyst/demo_forms"
    find(".chat-widget__toggle").click
  end

  it "steps through every question and submits the answers together" do
    within(".chat-widget__question") do
      expect(page).to have_css(".chat-widget__question-counter", text: "1 of 2")
      expect(page).to have_css("legend", text: "Which option do you prefer?")
      expect(page).to have_no_css("legend", text: "What should the form be called?")
      expect(page).to have_no_button("Submit answers")

      click_button "Next"
      expect(page).to have_text("Pick an option or type an answer to continue.")

      find(".chat-widget__option", text: "Option B").click
      expect(page).to have_css(".chat-widget__question-counter", text: "1 of 2")
      expect(page).to have_no_text("Pick an option or type an answer to continue.")

      click_button "Next"
      expect(page).to have_css(".chat-widget__question-counter", text: "2 of 2")
      expect(page).to have_css("legend", text: "What should the form be called?")

      click_button "Back"
      expect(page).to have_checked_field("answers[0][selected][]", with: "Option B", visible: :all)
      click_button "Next"

      click_button "Submit answers"
      expect(page).to have_text("Pick an option or type an answer to continue.")

      fill_in "answers[1][text]", with: "Leave form"
      click_button "Submit answers"
    end

    expect(page).to have_no_css(".chat-widget__question")
    first_id, second_id = artifact.questions.pluck("id")
    expect(artifact.reload.response["answers"]).to eq([
      {"question_id" => first_id, "selected" => ["Option B"]},
      {"question_id" => second_id, "text" => "Leave form"}
    ])
  end

  it "only lets the progress bar jump past answered questions" do
    within(".chat-widget__question") do
      all(".chat-widget__question-dot").last.click

      expect(page).to have_css(".chat-widget__question-counter", text: "1 of 2")
      expect(page).to have_text("Pick an option or type an answer to continue.")
    end
  end

  context "when a question is optional" do
    let!(:artifact) { FactoryBot.create(:ct_bot_artifact, :mixed_requirement, ct_bot_message: bot_message) }

    it "marks optional questions and lets them be skipped" do
      within(".chat-widget__question") do
        click_button "Next"
        expect(page).to have_text("Pick an option or type an answer to continue.")

        find(".chat-widget__option", text: "Option B").click
        click_button "Next"
        expect(page).to have_css(".chat-widget__question-counter", text: "2 of 2")
        expect(page).to have_text("(Optional)")

        click_button "Submit answers"
      end

      expect(page).to have_no_css(".chat-widget__question")
      expect(artifact.reload.response["answers"]).to eq([
        {"question_id" => artifact.questions[0]["id"], "selected" => ["Option B"]}
      ])
    end
  end
end
