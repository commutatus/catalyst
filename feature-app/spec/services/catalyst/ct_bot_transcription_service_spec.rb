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
    expect_any_instance_of(RubyLLM::Context).to receive(:transcribe) do |_context, _path, **options|
      expect(options[:owner]).to eq(transcription)
      transcription_result(entries: [usage_entry])
    end

    described_class.call(transcription)
    expect(transcription.reload).to have_attributes(status: "success", text: "hello world")
  end

  it "uses OpenRouter with the voice key only" do
    stub_catalyst_ai(env: {"CATALYST_AI_API_KEY" => "chat-key", "CATALYST_AI_TRANSCRIPTION_API_KEY" => "voice-key"})
    expect(RubyLLM::Transcription).to receive(:transcribe) do |_path, context:, **options|
      expect(context.config.openrouter_api_key).to eq("voice-key")
      expect(options).to include(provider: :openrouter, provider_options: {input_audio: {format: "webm"}})
      transcription_result(entries: [usage_entry])
    end

    described_class.call(transcription)
  end

  it "sends recordings to another OpenAI-compatible endpoint" do
    request = nil
    server = TCPServer.new("127.0.0.1", 0)
    thread = Thread.new do
      client = server.accept
      headers = client.gets("\r\n\r\n")
      request = headers + client.read(headers[/content-length: (\d+)/i, 1].to_i)
      body = {text: "hello from the endpoint"}.to_json
      client.write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n#{body}")
      client.close
    end
    stub_catalyst_ai(env: {"CATALYST_AI_API_KEY" => "chat-key", "CATALYST_AI_TRANSCRIPTION_API_KEY" => "voice-key",
                           "CATALYST_AI_TRANSCRIPTION_ENDPOINT" => "http://127.0.0.1:#{server.addr[1]}/v1"})
    Catalyst::PlatformSetting.create!(name: "Catalyst AI Transcription Model", value: "local-whisper")

    described_class.call(transcription)
    thread.join(5)

    expect(transcription.reload).to have_attributes(status: "success", text: "hello from the endpoint")
    expect(request).to start_with("POST /v1/audio/transcriptions")
    expect(request).to match(/authorization: Bearer voice-key/i).and include("local-whisper", "fake audio bytes")
    expect(request).not_to include("chat-key", "input_audio")
  ensure
    thread&.kill
    server&.close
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
