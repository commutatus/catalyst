require "rails_helper"

RSpec.describe Catalyst::BotMessage, type: :model do
  let(:conversation) { FactoryBot.create(:ct_bot_conversation) }

  before do
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
  end

  describe "validations" do
    it "is valid with content" do
      message = FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      expect(message).to be_valid
    end

    it "requires content for a user message without files" do
      message = FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation, content: nil)

      expect(message).not_to be_valid
      expect(message.errors[:content]).to include("can't be blank")
    end

    it "allows a pending assistant message without content" do
      message = FactoryBot.build(:ct_bot_message, :pending_reply, ct_bot_conversation: conversation)

      expect(message).to be_valid
    end

    it "does not allow a completed assistant message without content or files" do
      message = FactoryBot.build(:ct_bot_message, ct_bot_conversation: conversation, content: nil)

      expect(message).not_to be_valid
      expect(message.errors[:content]).to include("can't be blank")
    end

    it "allows a user message without content when files are attached" do
      message = FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation, content: nil)
      message.attachments.attach(io: File.open(Rails.root.join("spec/support/fixtures/download.txt")),
        filename: "download.txt", content_type: "text/plain")

      expect(message).to be_valid
    end

    it "rejects files larger than the size limit" do
      message = FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation, content: nil)
      message.attachments.attach(io: StringIO.new("x" * (Catalyst::BotMessage::MAX_FILE_SIZE + 1)),
        filename: "too_big.txt", content_type: "text/plain")

      expect(message).not_to be_valid
      expect(message.errors[:attachments]).to include("must be smaller than 10MB each")
    end

    it "does not allow a user message while the previous one is still processing" do
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      message = FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      expect(message).not_to be_valid
      expect(message.errors[:base]).to include("cannot be sent while the previous message is still processing")
    end

    it "does not allow a user message while a reply is running" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      conversation.update!(claim_token: SecureRandom.uuid, claimed_until: 1.minute.from_now)

      message = FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      expect(message).not_to be_valid
      expect(message.errors[:base]).to include("cannot be sent while the previous message is still processing")
    end

    it "allows a user message once the previous reply completes" do
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)

      expect(FactoryBot.build(:ct_bot_message, :from_user, ct_bot_conversation: conversation)).to be_valid
    end

    it "allows an assistant message while a user message is still processing" do
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      expect(FactoryBot.build(:ct_bot_message, ct_bot_conversation: conversation)).to be_valid
    end
  end

  describe "callbacks" do
    it "sets completed_at when saved as a non-pending message" do
      message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)

      expect(message.completed_at).to be_present
    end

    it "leaves completed_at blank while the message is pending" do
      message = FactoryBot.create(:ct_bot_message, :pending_reply, ct_bot_conversation: conversation)

      expect(message.completed_at).to be_nil
    end

    it "sets completed_at when a pending message finishes" do
      message = FactoryBot.create(:ct_bot_message, :pending_reply, ct_bot_conversation: conversation)
      message.update!(status: :success, content: "Done")

      expect(message.completed_at).to be_present
    end

    it "marks a pending assistant message as success once the model finishes it" do
      message = FactoryBot.create(:ct_bot_message, :pending_reply, ct_bot_conversation: conversation)
      message.update!(finish_reason: "tool_calls")

      expect(message).to be_success
    end

    it "enqueues the reply job for a user message" do
      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      expect(Catalyst::BotReplyJob).to have_received(:perform_later).with(conversation.id)
    end

    it "does not request a reply for an assistant message" do
      FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)

      expect(Catalyst::BotReplyJob).not_to have_received(:perform_later)
    end

    it "closes open question artifacts when a user message is created" do
      artifact = FactoryBot.create(:ct_bot_artifact,
        ct_bot_message: FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation))

      FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)

      expect(artifact.reload).not_to be_open
    end
  end

  describe "scopes" do
    describe ".unread" do
      let!(:unread_message) { FactoryBot.create(:ct_bot_message, :unread, ct_bot_conversation: conversation) }
      let!(:read_message) { FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation) }

      it "returns only unread messages" do
        expect(Catalyst::BotMessage.unread).to include(unread_message)
        expect(Catalyst::BotMessage.unread).not_to include(read_message)
      end
    end

    describe ".only_current_user" do
      let(:current_user) { FactoryBot.create(:user) }
      let!(:own_message) do
        FactoryBot.create(:ct_bot_message,
          ct_bot_conversation: FactoryBot.create(:ct_bot_conversation, user: current_user))
      end
      let!(:other_message) { FactoryBot.create(:ct_bot_message) }

      it "returns only messages from the current user's conversations" do
        allow(Current).to receive(:user).and_return(current_user)

        expect(Catalyst::BotMessage.only_current_user).to include(own_message)
        expect(Catalyst::BotMessage.only_current_user).not_to include(other_message)
      end
    end
  end

  describe "#unread?" do
    it "is true when the message is not read" do
      expect(FactoryBot.build(:ct_bot_message, :unread)).to be_unread
    end

    it "is false when the message is read" do
      expect(FactoryBot.build(:ct_bot_message, read: true)).not_to be_unread
    end
  end

  describe "#refresh_total_cost!" do
    it "sums the message usage ledger and refreshes the conversation total" do
      message = FactoryBot.create(:ct_bot_message, ct_bot_conversation: conversation)
      Catalyst::RubyLlmUsage.create!(message:, operation: "chat", provider: "openrouter", model: "test",
        status: "succeeded", total_cost: 1.5)
      Catalyst::RubyLlmUsage.create!(message:, operation: "chat", provider: "openrouter", model: "test",
        status: "succeeded", total_cost: 0.5)

      expect(message.reload.total_cost_cents).to eq(200)
      expect(conversation.reload.total_cost_cents).to eq(200)
    end
  end
end
