require "rails_helper"

RSpec.describe Catalyst::CtBotTranscriptionService do
  let(:user) { FactoryBot.create(:user) }
  let(:transcription) { FactoryBot.create(:ct_bot_transcription, user:) }

  before do
    allow(Catalyst::BotTranscriptionJob).to receive(:perform_later)
    allow(Catalyst::BotReplyJob).to receive(:perform_later)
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

  it "rolls usage recorded through the RubyLLM ledger up to the transcription total cost" do
    RubyLLM::Accounting::Usage.record(
      RubyLLM::Accounting::Usage::Entry.new(
        operation: :transcription, provider: "openrouter", model: "openai/gpt-transcribe",
        status: :succeeded, tokens: RubyLLM::Tokens.new, cost: RubyLLM::Cost.from_h({input: 0.25, total: 0.25}),
        owner: transcription
      )
    )

    expect(transcription.ruby_llm_usages.count).to eq(1)
    expect(transcription.reload.total_cost_cents).to eq(25)
  end

  it "exposes usage ledger rows owned by the transcription" do
    usage = Catalyst::RubyLlmUsage.create!(
      operation: "transcription", provider: "openrouter", model: "openai/gpt-transcribe",
      status: "succeeded", owner: transcription
    )

    expect(transcription.ruby_llm_usages).to eq([usage])
  end
end
