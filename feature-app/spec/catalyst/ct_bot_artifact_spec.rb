require "rails_helper"

RSpec.describe Catalyst::BotArtifact, type: :model do
  let(:conversation) { FactoryBot.create(:ct_bot_conversation) }
  let(:bot_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }
  let(:artifact) { FactoryBot.create(:ct_bot_artifact, ct_bot_message: bot_message) }

  before do
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
  end

  def question_id(artifact, index = 0) = artifact.questions[index]["id"]

  describe "validations" do
    it "is valid with a question payload" do
      expect(artifact).to be_valid
    end

    it "requires questions in the payload" do
      invalid_artifact = FactoryBot.build(:ct_bot_artifact, ct_bot_message: bot_message, payload: {})

      expect(invalid_artifact).not_to be_valid
      expect(invalid_artifact.errors[:payload]).to include("must include questions")
    end

    it "requires a text for every question" do
      invalid_artifact = FactoryBot.build(:ct_bot_artifact, ct_bot_message: bot_message,
        payload: {"questions" => [{"question" => "Name?", "type" => "text"}, {"question" => " ", "type" => "text"}]})

      expect(invalid_artifact).not_to be_valid
      expect(invalid_artifact.errors[:payload]).to include("must give every question a text")
    end

    it "rejects question types outside QUESTION_TYPES" do
      invalid_artifact = FactoryBot.build(:ct_bot_artifact, ct_bot_message: bot_message,
        payload: {"questions" => [{"question" => "Pick a date", "type" => "date"}]})

      expect(invalid_artifact).not_to be_valid
      expect(invalid_artifact.errors[:payload]).to include("must give every question a type from QUESTION_TYPES")
    end

    it "requires is_required to be a boolean when present" do
      invalid_artifact = FactoryBot.build(:ct_bot_artifact, ct_bot_message: bot_message,
        payload: {"questions" => [{"question" => "Name?", "type" => "text", "is_required" => "yes"}]})

      expect(invalid_artifact).not_to be_valid
      expect(invalid_artifact.errors[:payload]).to include("must give every question a boolean is_required")
    end
  end

  describe "question ids" do
    it "assigns a unique UUID to every question on create" do
      multi = FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message)

      ids = multi.reload.questions.pluck("id")
      expect(ids).to all(match(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/))
      expect(ids.uniq.size).to eq(2)
    end
  end

  describe "#open?" do
    it "is open when closed_at is blank" do
      expect(artifact).to be_open
    end

    it "is not open once closed" do
      closed_artifact = FactoryBot.create(:ct_bot_artifact, :closed, ct_bot_message: bot_message)

      expect(closed_artifact).not_to be_open
    end
  end

  describe "#to_partial_path" do
    it "points to the chat widget partial for its kind" do
      expect(artifact.to_partial_path).to eq("catalyst/chat_widget/artifacts/question")
    end
  end

  describe "#answer!" do
    let(:user_messages) { conversation.ct_bot_messages.where(role: :user) }

    it "stores the selected labels, closes the artifact and posts a user message" do
      expect(artifact.answer!([{selected: ["Option A"]}])).to be(true)

      expect(artifact.reload).not_to be_open
      expect(artifact.response).to eq({"answers" => [{"question_id" => question_id(artifact), "selected" => ["Option A"]}]})
      answer_message = user_messages.last
      expect(answer_message.content.to_plain_text).to eq("Option A")
      expect(answer_message.status).to eq("success")
    end

    it "queues a bot reply for the posted user message" do
      artifact.answer!([{selected: ["Option A"]}])

      expect(Catalyst::BotReplyJob).to have_received(:perform_later).with(conversation.id)
    end

    it "returns false and keeps the artifact open when the answer is empty" do
      expect(artifact.answer!([])).to be(false)
      expect(artifact.answer!([{selected: [""], text: " "}])).to be(false)

      expect(artifact.reload).to be_open
      expect(user_messages).to be_empty
    end

    it "returns false for labels that are not in the options" do
      expect(artifact.answer!([{selected: ["Unknown option"]}])).to be(false)

      expect(artifact.reload).to be_open
      expect(user_messages).to be_empty
    end

    it "returns false for multiple labels when single select" do
      expect(artifact.answer!([{selected: ["Option A", "Option B"]}])).to be(false)

      expect(artifact.reload).to be_open
      expect(user_messages).to be_empty
    end

    it "accepts multiple labels when multi select" do
      multi_artifact = FactoryBot.create(:ct_bot_artifact, :multi_select, ct_bot_message: bot_message)

      expect(multi_artifact.answer!([{selected: ["Option A", "Option B"]}])).to be(true)
      expect(multi_artifact.response["answers"]).to eq([{"question_id" => question_id(multi_artifact), "selected" => ["Option A", "Option B"]}])
      expect(user_messages.last.content.to_plain_text).to eq("Option A, Option B")
    end

    it "accepts a typed Other answer instead of an option" do
      expect(artifact.answer!([{text: "  Option D  "}])).to be(true)

      expect(artifact.response["answers"]).to eq([{"question_id" => question_id(artifact), "text" => "Option D"}])
      expect(user_messages.last.content.to_plain_text).to eq("Option D")
    end

    it "returns false for an option plus a typed answer when single select" do
      expect(artifact.answer!([{selected: ["Option A"], text: "Option D"}])).to be(false)
      expect(artifact.reload).to be_open
    end

    it "combines options and a typed answer when multi select" do
      multi_artifact = FactoryBot.create(:ct_bot_artifact, :multi_select, ct_bot_message: bot_message)

      expect(multi_artifact.answer!([{selected: ["Option A"], text: "Option D"}])).to be(true)
      expect(multi_artifact.response["answers"])
        .to eq([{"question_id" => question_id(multi_artifact), "selected" => ["Option A"], "text" => "Option D"}])
      expect(user_messages.last.content.to_plain_text).to eq("Option A, Option D")
    end

    it "requires a typed answer for text questions and ignores labels" do
      text_artifact = FactoryBot.create(:ct_bot_artifact, :text, ct_bot_message: bot_message)

      expect(text_artifact.answer!([{selected: ["Option A"], text: " "}])).to be(false)
      expect(text_artifact.answer!([{selected: ["Option A"], text: "Leave form"}])).to be(true)
      expect(text_artifact.response["answers"]).to eq([{"question_id" => question_id(text_artifact), "text" => "Leave form"}])
    end

    it "returns false when the artifact is already closed" do
      artifact.answer!([{selected: ["Option A"]}])

      expect(artifact.answer!([{selected: ["Option B"]}])).to be(false)
      expect(artifact.reload.response["answers"]).to eq([{"question_id" => question_id(artifact), "selected" => ["Option A"]}])
      expect(user_messages.count).to eq(1)
    end

    context "with multiple questions" do
      let(:multi) { FactoryBot.create(:ct_bot_artifact, :multiple_questions, ct_bot_message: bot_message) }

      it "stores one answer per question and posts each question with its answer" do
        expect(multi.answer!([{selected: ["Option B"]}, {text: "Leave form"}])).to be(true)

        expect(multi.response["answers"]).to eq([
          {"question_id" => question_id(multi, 0), "selected" => ["Option B"]},
          {"question_id" => question_id(multi, 1), "text" => "Leave form"}
        ])
        expect(user_messages.sole.content.to_plain_text).to eq(
          "Which option do you prefer? — Option B\nWhat should the form be called? — Leave form"
        )
      end

      it "returns false and keeps the artifact open when any question is unanswered" do
        expect(multi.answer!([{selected: ["Option B"]}])).to be(false)
        expect(multi.answer!([{selected: ["Option B"]}, {text: " "}])).to be(false)

        expect(multi.reload).to be_open
        expect(user_messages).to be_empty
      end

      it "returns false when any answer is invalid for its question" do
        expect(multi.answer!([{selected: ["Unknown"]}, {text: "Leave form"}])).to be(false)
        expect(multi.reload).to be_open
      end

      it "escapes HTML in the posted answers" do
        multi.answer!([{selected: ["Option A"]}, {text: "<b>Leave</b>"}])

        expect(user_messages.sole.content.body.to_html).to include("&lt;b&gt;Leave&lt;/b&gt;")
      end
    end

    context "with optional questions" do
      let(:optional) { FactoryBot.create(:ct_bot_artifact, :optional_select, ct_bot_message: bot_message) }
      let(:mixed) { FactoryBot.create(:ct_bot_artifact, :mixed_requirement, ct_bot_message: bot_message) }

      it "accepts a skipped optional question and posts Skipped as the answer" do
        expect(optional.answer!([{text: " "}])).to be(true)

        expect(optional.reload).not_to be_open
        expect(optional.response["answers"]).to eq([])
        expect(user_messages.sole.content.to_plain_text).to eq("Skipped")
      end

      it "still rejects an invalid answer on an optional question" do
        expect(optional.answer!([{selected: ["Unknown option"]}])).to be(false)

        expect(optional.reload).to be_open
        expect(user_messages).to be_empty
      end

      it "keeps the artifact open while a required question is unanswered" do
        expect(mixed.answer!([nil, {text: "Notes"}])).to be(false)
        expect(mixed.answer!([{text: " "}, {text: "Notes"}])).to be(false)

        expect(mixed.reload).to be_open
        expect(user_messages).to be_empty
      end

      it "submits with only the required answer and marks the optional question as skipped" do
        expect(mixed.answer!([{selected: ["Option B"]}, {text: " "}])).to be(true)

        expect(mixed.response["answers"]).to eq([{"question_id" => question_id(mixed), "selected" => ["Option B"]}])
        expect(user_messages.sole.content.to_plain_text)
          .to eq("Which option do you prefer? — Option B\nAny extra notes? — Skipped")
      end
    end
  end

  describe "confirmation" do
    let(:confirmation) { FactoryBot.create(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message) }

    it "requires tool calls in the payload" do
      invalid = FactoryBot.build(:ct_bot_artifact, :confirmation, ct_bot_message: bot_message,
        payload: {})

      expect(invalid).not_to be_valid
      expect(invalid.errors[:payload]).to include("must include tool calls")
    end

    it "points to the confirmation partial" do
      expect(confirmation.to_partial_path).to eq("catalyst/chat_widget/artifacts/confirmation")
    end

    describe "rendering" do
      it "renders the confirmation card with actions while open" do
        html = render_confirmation(confirmation)

        expect(html).to include("Confirm")
        expect(html).to include("Cancel")
        expect(html).to include('data-state="open"')
      end

      it "renders a cancelled card without actions after the user cancels" do
        confirmation.decide!(false)

        html = render_confirmation(confirmation)

        expect(html).not_to include('value="confirm"', 'value="cancel"')
        expect(html).to include("Cancelled")
        expect(html).to include('data-state="cancelled"')
      end

      it "renders a confirmed card without actions after the user confirms" do
        confirmation.decide!(true)

        html = render_confirmation(confirmation)

        expect(html).not_to include('value="confirm"', 'value="cancel"')
        expect(html).to include("Confirmed")
        expect(html).to include('data-state="confirmed"')
      end

      def render_confirmation(artifact)
        Catalyst::CtBotConversationsController.render(partial: artifact.to_partial_path, locals: {artifact:},
          assigns: {current_user: conversation.user})
      end
    end

    describe "#decide!" do
      it "records approval, closes the artifact and posts a Confirmed user message" do
        expect(confirmation.decide!(true)).to be(true)

        expect(confirmation.reload).not_to be_open
        expect(confirmation).to be_approved
        expect(conversation.ct_bot_messages.user.last.content.to_plain_text).to eq("Confirmed")
        expect(Catalyst::BotReplyJob).to have_received(:perform_later).with(conversation.id)
      end

      it "records a cancellation and posts a Cancelled user message" do
        expect(confirmation.decide!(false)).to be(true)

        expect(confirmation.reload).not_to be_approved
        expect(confirmation.response["approved"]).to be(false)
        expect(conversation.ct_bot_messages.user.last.content.to_plain_text).to eq("Cancelled")
      end

      it "returns false once decided" do
        confirmation.decide!(true)

        expect(confirmation.decide!(false)).to be(false)
        expect(confirmation.reload).to be_approved
        expect(conversation.ct_bot_messages.user.count).to eq(1)
      end

      it "returns false for question artifacts" do
        expect(artifact.decide!(true)).to be(false)
        expect(artifact.reload).to be_open
      end
    end
  end
end
