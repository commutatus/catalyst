require "rails_helper"

RSpec.describe CtBotArtifact, type: :model do
  let(:conversation) { FactoryBot.create(:ct_bot_conversation) }
  let(:bot_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }
  let(:artifact) { FactoryBot.create(:ct_bot_artifact, ct_bot_message: bot_message) }

  before do
    allow(CtBotReplyJob).to receive(:perform_later)
  end

  describe "validations" do
    it "is valid with a question payload" do
      expect(artifact).to be_valid
    end

    it "requires a question in the payload" do
      invalid_artifact = FactoryBot.build(:ct_bot_artifact, ct_bot_message: bot_message, payload: {})

      expect(invalid_artifact).not_to be_valid
      expect(invalid_artifact.errors[:payload]).to include("must include a question")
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
      expect(artifact.to_partial_path).to eq("cm_admin/chat_widget/artifacts/question")
    end
  end

  describe "#answer!" do
    it "stores the selected labels, closes the artifact and posts a user message" do
      expect(artifact.answer!(["Option A"])).to be(true)

      expect(artifact.reload).not_to be_open
      expect(artifact.response["selected"]).to eq(["Option A"])
      answer_message = conversation.ct_bot_messages.where(role: :user).last
      expect(answer_message.content.to_plain_text).to include("Option A")
      expect(answer_message.status).to eq("success")
    end

    it "queues a bot reply for the posted user message" do
      artifact.answer!(["Option A"])

      pending_reply = conversation.ct_bot_messages.assistant.pending.last
      expect(CtBotReplyJob).to have_received(:perform_later).with(pending_reply.id)
    end

    it "returns false and keeps the artifact open when labels are empty" do
      expect(artifact.answer!([])).to be(false)
      expect(artifact.answer!([""])).to be(false)

      expect(artifact.reload).to be_open
      expect(conversation.ct_bot_messages.where(role: :user)).to be_empty
    end

    it "returns false for labels that are not in the options" do
      expect(artifact.answer!(["Unknown option"])).to be(false)

      expect(artifact.reload).to be_open
      expect(conversation.ct_bot_messages.where(role: :user)).to be_empty
    end

    it "returns false for multiple labels when multi_select is off" do
      expect(artifact.answer!(["Option A", "Option B"])).to be(false)

      expect(artifact.reload).to be_open
      expect(conversation.ct_bot_messages.where(role: :user)).to be_empty
    end

    it "accepts multiple labels when multi_select is on" do
      multi_artifact = FactoryBot.create(:ct_bot_artifact, :multi_select, ct_bot_message: bot_message)

      expect(multi_artifact.answer!(["Option A", "Option B"])).to be(true)
      expect(multi_artifact.response["selected"]).to eq(["Option A", "Option B"])
      answer_message = conversation.ct_bot_messages.where(role: :user).last
      expect(answer_message.content.to_plain_text).to include("Option A, Option B")
    end

    it "returns false when the artifact is already closed" do
      artifact.answer!(["Option A"])

      expect(artifact.answer!(["Option B"])).to be(false)
      expect(artifact.reload.response["selected"]).to eq(["Option A"])
      expect(conversation.ct_bot_messages.where(role: :user).count).to eq(1)
    end
  end
end
