require "rails_helper"

RSpec.describe Catalyst::AiEndpoint do
  let(:chat) { described_class.chat }
  let(:transcription) { described_class.transcription }

  it "defaults to OpenRouter and is not configured until it has a key" do
    stub_catalyst_ai

    expect([chat, transcription]).to all(have_attributes(url: "https://openrouter.ai/api/v1", api_key: nil,
      provider: :openrouter, configured?: false))
  end

  it "reads each key from its own environment variable" do
    stub_catalyst_ai(env: {"CATALYST_AI_API_KEY" => "chat-key"})
    expect(chat).to have_attributes(api_key: "chat-key", configured?: true)
    expect(transcription).to have_attributes(api_key: nil, configured?: false)

    stub_catalyst_ai(env: {"CATALYST_AI_TRANSCRIPTION_API_KEY" => "voice-key"})
    expect(chat.api_key).to be_nil
    expect(transcription.api_key).to eq("voice-key")
  end

  it "prefers credentials, and ignores blank ones" do
    env = {"CATALYST_AI_ENDPOINT" => "https://env.example.com/v1", "CATALYST_AI_API_KEY" => "env-key"}

    stub_catalyst_ai(credentials: {endpoint: "https://llm.example.com/v1/", api_key: "credentials-key"}, env:)
    expect(chat).to have_attributes(url: "https://llm.example.com/v1", api_key: "credentials-key")

    stub_catalyst_ai(credentials: {endpoint: "", api_key: ""}, env:)
    expect(chat).to have_attributes(url: "https://env.example.com/v1", api_key: "env-key")
  end

  it "uses the platform setting first for the chat URL only" do
    stub_catalyst_ai(credentials: {endpoint: "https://credentials.example.com/v1", api_key: "key"})
    setting = Catalyst::PlatformSetting.create!(name: "Catalyst AI Endpoint", value: "https://setting.example.com/v1/")

    expect(chat).to have_attributes(url: "https://setting.example.com/v1", api_key: "key", provider: :custom_endpoint)
    expect(transcription.url).to eq("https://openrouter.ai/api/v1")

    setting.update!(value: "")
    expect(chat.url).to eq("https://credentials.example.com/v1")
  end

  it "accepts only http(s) URLs in the platform setting" do
    setting = Catalyst::PlatformSetting.new(name: "Catalyst AI Endpoint", value: "llm.example.com/v1")
    expect(setting).not_to be_valid

    setting.value = "https://llm.example.com/v1"
    expect(setting).to be_valid
  end

  it "ignores the names it replaced" do
    stub_catalyst_ai(env: {"CATALYST_AI_OPENROUTER_API_KEY" => "old", "CATALYST_AI_CUSTOM_ENDPOINT_API_KEY" => "old"})

    expect(chat.api_key).to be_nil
    expect(transcription.api_key).to be_nil
  end

  it "gives a key only to the provider of its endpoint" do
    stub_catalyst_ai(env: {"CATALYST_AI_ENDPOINT" => "https://llm.example.com/v1", "CATALYST_AI_API_KEY" => "endpoint-key"})
    config = RubyLLM.config.dup
    chat.apply_to(config)

    expect(config).to have_attributes(openrouter_api_key: nil, custom_endpoint_api_key: "endpoint-key",
      custom_endpoint_api_base: "https://llm.example.com/v1")
  end
end
