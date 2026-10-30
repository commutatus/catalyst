require "rails_helper"

RSpec.describe CtBotTranscription, type: :model do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(CtBotTranscriptionJob).to receive(:perform_later)
    allow(CtBotReplyJob).to receive(:perform_later)
  end

  describe "validations" do
    it "is valid with audio and a request_id" do
      transcription = FactoryBot.build(:ct_bot_transcription, user:)

      expect(transcription).to be_valid
    end

    it "requires audio" do
      transcription = FactoryBot.build(:ct_bot_transcription, user:)
      transcription.audio.detach

      expect(transcription).not_to be_valid
      expect(transcription.errors[:audio]).to include("can't be blank")
    end

    it "requires a request_id matching the expected format" do
      expect(FactoryBot.build(:ct_bot_transcription, user:, request_id: "not a valid id!")).not_to be_valid
      expect(FactoryBot.build(:ct_bot_transcription, user:, request_id: "a" * 65)).not_to be_valid
      expect(FactoryBot.build(:ct_bot_transcription, user:, request_id: nil)).not_to be_valid
    end

    it "rejects unsupported audio formats" do
      transcription = FactoryBot.build(:ct_bot_transcription, user:)
      transcription.audio.attach(io: StringIO.new("not audio"),
        filename: "doc.txt", content_type: "text/plain")

      expect(transcription).not_to be_valid
      expect(transcription.errors[:audio]).to include("format is not supported")
    end

    it "rejects audio larger than the size limit" do
      transcription = FactoryBot.build(:ct_bot_transcription, user:)
      transcription.audio.attach(io: StringIO.new("x" * (CtBotTranscription::MAX_AUDIO_SIZE + 1)),
        filename: "too_big.webm", content_type: "audio/webm")

      expect(transcription).not_to be_valid
      expect(transcription.errors[:audio]).to include("must be smaller than 25MB")
    end
  end

  describe "callbacks" do
    it "enqueues the transcription job on create" do
      transcription = FactoryBot.create(:ct_bot_transcription, user:)

      expect(CtBotTranscriptionJob).to have_received(:perform_later).with(transcription.id)
    end

    it "sets completed_at when saved as a non-pending transcription" do
      transcription = FactoryBot.create(:ct_bot_transcription, :success, user:)

      expect(transcription.completed_at).to be_present
    end

    it "leaves completed_at blank while pending" do
      transcription = FactoryBot.create(:ct_bot_transcription, user:)

      expect(transcription.completed_at).to be_nil
    end

    it "sets completed_at when a pending transcription finishes" do
      transcription = FactoryBot.create(:ct_bot_transcription, user:)
      transcription.update!(status: :failed, error_message: "boom")

      expect(transcription.completed_at).to be_present
    end
  end

  describe "scopes" do
    describe ".only_current_user" do
      let!(:own_transcription) { FactoryBot.create(:ct_bot_transcription, user:) }
      let!(:other_transcription) { FactoryBot.create(:ct_bot_transcription) }

      it "returns only the current user's transcriptions" do
        allow(Current).to receive(:user).and_return(user)

        expect(CtBotTranscription.only_current_user).to include(own_transcription)
        expect(CtBotTranscription.only_current_user).not_to include(other_transcription)
      end
    end
  end

  describe "#refresh_total_cost!" do
    it "sums the cost trackings and refreshes the conversation total" do
      conversation = FactoryBot.create(:ct_bot_conversation, user:)
      transcription = FactoryBot.create(:ct_bot_transcription, user:, ct_bot_conversation: conversation)
      CtCostTracking.create!(trackable: transcription, provider: "openrouter", model: "test", total_cost_cents: 150)
      CtCostTracking.create!(trackable: transcription, provider: "openrouter", model: "test", total_cost_cents: 50)

      expect(transcription.reload.total_cost_cents).to eq(200)
      expect(conversation.reload.total_cost_cents).to eq(200)
    end

    it "does not fail without a conversation" do
      transcription = FactoryBot.create(:ct_bot_transcription, user:)
      CtCostTracking.create!(trackable: transcription, provider: "openrouter", model: "test", total_cost_cents: 150)

      expect(transcription.reload.total_cost_cents).to eq(150)
    end
  end

  describe "transcription linking" do
    let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }
    let!(:transcription) { FactoryBot.create(:ct_bot_transcription, user:, ct_bot_conversation: conversation) }

    it "links an unlinked transcription to a message created in a conversation" do
      CmAdmin::CtBotMessages::Create.call(
        user:, conversation_id: conversation.id,
        message_params: {content: "hello", ct_bot_transcription_ids: [transcription.id]}
      )

      message = conversation.ct_bot_messages.user.last
      expect(transcription.reload.ct_bot_message_id).to eq(message.id)
      expect(transcription.ct_bot_conversation_id).to eq(conversation.id)
    end

    it "links an unlinked transcription to the message when a conversation is created" do
      transcription.update!(ct_bot_conversation: nil)

      new_conversation = CmAdmin::CtBotConversations::Create.call(
        user:, message_params: {content: "hello", ct_bot_transcription_ids: [transcription.id]}
      )

      message = new_conversation.ct_bot_messages.user.last
      expect(transcription.reload.ct_bot_message_id).to eq(message.id)
      expect(transcription.ct_bot_conversation_id).to eq(new_conversation.id)
    end

    it "does not link a transcription that is already linked to a message" do
      message = FactoryBot.create(:ct_bot_message, :from_user, ct_bot_conversation: conversation)
      transcription.update!(ct_bot_message: message)

      CmAdmin::CtBotMessages::Create.call(
        user:, conversation_id: conversation.id,
        message_params: {content: "hello", ct_bot_transcription_ids: [transcription.id]}
      )

      expect(transcription.reload.ct_bot_message_id).to eq(message.id)
    end

    it "does not link another user's transcription" do
      other = FactoryBot.create(:ct_bot_transcription, ct_bot_conversation: conversation)

      CmAdmin::CtBotMessages::Create.call(
        user:, conversation_id: conversation.id,
        message_params: {content: "hello", ct_bot_transcription_ids: [other.id]}
      )

      expect(other.reload.ct_bot_message_id).to be_nil
    end
  end
end
