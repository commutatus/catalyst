require "rails_helper"

RSpec.describe Catalyst::BotAgent do
  let(:user) { FactoryBot.create(:user) }
  let(:endpoint) { "https://llm.example.com/v1" }

  around do |example|
    keys = %i[openrouter_api_key custom_endpoint_api_base custom_endpoint_api_key].index_with { |key| RubyLLM.config.public_send(key) }
    RubyLLM.config.openrouter_api_key = "openrouter-key"
    RubyLLM.config.custom_endpoint_api_base = nil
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
    RubyLLM.config.custom_endpoint_api_base = endpoint
    set("Catalyst AI Model", model)
  end

  def create_chat = described_class.create(title: "Test", user:)

  def provider_of(chat) = chat.to_llm.instance_variable_get(:@provider)

  it "uses OpenRouter when no other endpoint is set" do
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

  it "moves an existing chat to the endpoint and back when the endpoint changes" do
    chat = create_chat

    use_endpoint
    expect(described_class.find(chat.id)).to have_attributes(provider: "custom_endpoint", model_id: "local-model")

    RubyLLM.config.custom_endpoint_api_base = nil
    set("Catalyst AI Model", "")
    expect(described_class.find(chat.id)).to have_attributes(provider: "openrouter", model_id: "openai/gpt-5.6-sol")
  end

  it "follows the model setting on the endpoint but keeps a chat's model on OpenRouter" do
    openrouter_chat = create_chat
    set("Catalyst AI Model", "openai/gpt-5.6")
    expect(described_class.find(openrouter_chat.id).model_id).to eq("openai/gpt-5.6-sol")

    use_endpoint(model: "first-model")
    endpoint_chat = create_chat
    set("Catalyst AI Model", "second-model")
    expect(described_class.find(endpoint_chat.id).model_id).to eq("second-model")
  end

  it "is configured with an endpoint and no OpenRouter key" do
    RubyLLM.config.openrouter_api_key = nil
    expect(described_class).not_to be_configured

    use_endpoint
    expect(described_class).to be_configured
  end

  it "rejects an endpoint that isn't an http(s) URL" do
    use_endpoint
    RubyLLM.config.custom_endpoint_api_base = "llm.example.com/v1"

    expect { provider_of(create_chat).api_base }.to raise_error(RubyLLM::ConfigurationError, /custom_endpoint_api_base/)
  end
end
