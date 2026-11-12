require "rails_helper"

RSpec.describe CmAdmin::CtBotTranscriptionService do
  let(:user) { FactoryBot.create(:user) }
  let(:transcription) { FactoryBot.create(:ct_bot_transcription, user:) }

  before do
    allow(CtBotTranscriptionJob).to receive(:perform_later)
    allow(CtBotReplyJob).to receive(:perform_later)
  end

  after do
    Current.reset
  end

  def transcription_result(entries:)
    RubyLLM::Transcription.new(text: "hello world", model: "openai/gpt-transcribe",
      language: "en", duration: 12.5).tap do |result|
      result.ruby_llm_usage_entries = entries
    end
  end

  def usage_entry(cost: 0.01, **tokens)
    RubyLLM::Accounting::Usage::Entry.new(
      operation: :transcription,
      provider: "openrouter",
      model: "openai/gpt-transcribe",
      status: :succeeded,
      tokens: RubyLLM::Tokens.new(**tokens),
      cost: instance_double(RubyLLM::Cost, total: cost)
    )
  end

  it "attributes the provider call to the transcription" do
    expect(RubyLLM).to receive(:transcribe) do |_path, **options|
      expect(options[:owner]).to eq(transcription)
      transcription_result(entries: [usage_entry])
    end

    described_class.call(transcription)
    expect(transcription.reload).to have_attributes(status: "success", text: "hello world")
  end

  it "creates a cost tracking per usage entry" do
    entries = [
      usage_entry(input: 100, output: 20, audio_seconds: 12.5, cost: 0.01),
      usage_entry(input: 50, output: 10, audio_seconds: 6.0, cost: 0.005)
    ]
    allow(RubyLLM).to receive(:transcribe).and_return(transcription_result(entries:))

    expect { described_class.call(transcription) }
      .to change { transcription.cost_trackings.count }.by(2)

    tracking = transcription.cost_trackings.first
    expect(tracking).to have_attributes(
      provider: "openrouter",
      model: "openai/gpt-transcribe",
      input_tokens: 100,
      output_tokens: 20,
      cache_read_tokens: 0,
      thinking_tokens: 0,
      total_cost_cents: 1
    )
    expect(tracking.details).to include(
      "operation" => "transcription",
      "status" => "succeeded",
      "audio_seconds" => 12.5,
      "language" => "en",
      "duration" => 12.5
    )
  end

  it "exposes usage ledger rows owned by the transcription" do
    usage = RubyLLM::ActiveRecord::Usage.create!(
      operation: "transcription", provider: "openrouter", model: "openai/gpt-transcribe",
      status: "succeeded", owner: transcription
    )

    expect(transcription.ruby_llm_usages).to eq([usage])
  end
end
