require "rails_helper"

RSpec.describe Catalyst::BotTranscription, type: :model do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst::BotTranscriptionJob).to receive(:perform_later)
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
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

    it "limits how many recordings a user can send" do
      user = FactoryBot.create(:user)
      allow(Catalyst::BotUsageLimits).to receive(:[]).and_call_original
      allow(Catalyst::BotUsageLimits).to receive(:[]).with(:transcriptions_per_minute).and_return(1)
      allow(Catalyst::BotUsageLimits).to receive(:[]).with(:transcriptions_per_day).and_return(2)
      build_recording = -> { FactoryBot.build(:ct_bot_transcription, user:).tap(&:validate) }
      FactoryBot.create(:ct_bot_transcription, user:)

      expect(build_recording.call.errors[:base]).to eq([Catalyst::BotUsageLimits::RATE_MESSAGE])
      expect(FactoryBot.build(:ct_bot_transcription)).to be_valid

      Catalyst::BotTranscription.update_all(created_at: 2.minutes.ago)
      FactoryBot.create(:ct_bot_transcription, user:)
      expect(build_recording.call.errors[:base]).to eq([Catalyst::BotUsageLimits::DAILY_MESSAGE])
    end

    it "rejects audio larger than the size limit" do
      transcription = FactoryBot.build(:ct_bot_transcription, user:)
      transcription.audio.attach(io: StringIO.new("x" * (Catalyst::BotTranscription::MAX_AUDIO_SIZE + 1)),
        filename: "too_big.webm", content_type: "audio/webm")

      expect(transcription).not_to be_valid
      expect(transcription.errors[:audio]).to include("must be smaller than 25MB")
    end
  end

  describe "callbacks" do
    it "enqueues the transcription job on create" do
      transcription = FactoryBot.create(:ct_bot_transcription, user:)

      expect(Catalyst::BotTranscriptionJob).to have_received(:perform_later).with(transcription.id)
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

        expect(Catalyst::BotTranscription.only_current_user).to include(own_transcription)
        expect(Catalyst::BotTranscription.only_current_user).not_to include(other_transcription)
      end
    end
  end

  describe "#refresh_total_cost!" do
    it "sums the usage ledger and refreshes the conversation total" do
      conversation = FactoryBot.create(:ct_bot_conversation, user:)
      transcription = FactoryBot.create(:ct_bot_transcription, user:, ct_bot_conversation: conversation)
      Catalyst::RubyLlmUsage.create!(owner: transcription, operation: "transcription", provider: "openrouter",
        model: "test", status: "succeeded", total_cost: 1.5)
      Catalyst::RubyLlmUsage.create!(owner: transcription, operation: "transcription", provider: "openrouter",
        model: "test", status: "succeeded", total_cost: 0.5)

      expect(transcription.reload.total_cost_cents).to eq(200)
      expect(conversation.reload.total_cost_cents).to eq(200)
    end

    it "does not fail without a conversation" do
      transcription = FactoryBot.create(:ct_bot_transcription, user:)
      Catalyst::RubyLlmUsage.create!(owner: transcription, operation: "transcription", provider: "openrouter",
        model: "test", status: "succeeded", total_cost: 1.5)

      expect(transcription.reload.total_cost_cents).to eq(150)
    end
  end
end
