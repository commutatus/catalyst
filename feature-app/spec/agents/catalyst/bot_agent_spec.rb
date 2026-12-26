require "rails_helper"

RSpec.describe Catalyst::BotAgent do
  let(:user) { FactoryBot.create(:user) }
  let(:endpoint) { "https://llm.example.com/v1" }

  around do |example|
    keys = %i[openrouter_api_key custom_endpoint_api_key].index_with { |key| RubyLLM.config.public_send(key) }
    RubyLLM.config.openrouter_api_key = "openrouter-key"
    RubyLLM.config.custom_endpoint_api_key = "endpoint-key"
    example.run
  ensure
    keys.each { |key, value| RubyLLM.config.public_send(:"#{key}=", value) }
  end

  before { ::Current.user = user }
  after { ::Current.reset }

  def set(name, value)
    Catalyst::PlatformSetting.find_or_initialize_by(name:).update!(value:)
  end

  def use_endpoint(model: "local-model")
    set("CT Bot Endpoint", endpoint)
    set("CT Bot Model", model)
  end

  def create_chat = described_class.create(title: "Test", user:)

  def provider_of(chat) = chat.to_llm.instance_variable_get(:@provider)

  it "uses OpenRouter when the endpoint setting is blank" do
    set("CT Bot Endpoint", "")
    chat = create_chat

    expect(chat).to have_attributes(provider: "openrouter", model_id: "openai/gpt-5.6-sol")
    expect(provider_of(chat).api_base).to eq("https://openrouter.ai/api/v1")
  end

  it "sends chats to the endpoint with its own key and a model OpenRouter doesn't know" do
    use_endpoint
    chat = described_class.find(create_chat.id)

    expect(chat).to have_attributes(provider: "custom_endpoint", model_id: "local-model")
    expect(provider_of(chat).api_base).to eq(endpoint)
    expect(provider_of(chat).headers).to eq("Authorization" => "Bearer endpoint-key")
  end

  it "sends no key when the endpoint has none" do
    RubyLLM.config.custom_endpoint_api_key = nil
    use_endpoint

    expect(provider_of(create_chat).headers).to eq({})
  end

  it "sends instructions with the system role" do
    use_endpoint

    expect(create_chat.to_llm.render[:messages].first[:role]).to eq("system")
  end

  it "moves an existing chat to the endpoint and back when the setting changes" do
    chat = create_chat

    use_endpoint
    expect(described_class.find(chat.id)).to have_attributes(provider: "custom_endpoint", model_id: "local-model")

    set("CT Bot Endpoint", "")
    set("CT Bot Model", "")
    expect(described_class.find(chat.id)).to have_attributes(provider: "openrouter", model_id: "openai/gpt-5.6-sol")
  end

  it "follows the model setting on the endpoint but keeps a chat's model on OpenRouter" do
    openrouter_chat = create_chat
    set("CT Bot Model", "openai/gpt-5.6")
    expect(described_class.find(openrouter_chat.id).model_id).to eq("openai/gpt-5.6-sol")

    use_endpoint(model: "first-model")
    endpoint_chat = create_chat
    set("CT Bot Model", "second-model")
    expect(described_class.find(endpoint_chat.id).model_id).to eq("second-model")
  end

  it "is configured with an endpoint and no OpenRouter key" do
    RubyLLM.config.openrouter_api_key = nil
    expect(described_class).not_to be_configured

    use_endpoint
    expect(described_class).to be_configured
  end

  it "rejects an endpoint that isn't an http(s) URL" do
    setting = Catalyst::PlatformSetting.new(name: "CT Bot Endpoint", value: "llm.example.com/v1")

    expect(setting).not_to be_valid
    expect(setting.errors[:value]).to be_present
  end
end
