require "rails_helper"

RSpec.describe Catalyst::BotUsageLimits do
  let(:config) { Catalyst::Configuration.new }

  it "keeps the defaults for limits the app does not set" do
    config.catalyst_ai_limits = {cost_per_day: nil, messages_per_day: 50}

    expect(config.catalyst_ai_limits).to eq(described_class::DEFAULTS.merge(cost_per_day: nil, messages_per_day: 50))
  end

  it "rejects an unknown limit" do
    expect { config.catalyst_ai_limits = {message_per_day: 50} }.to raise_error(ArgumentError, /message_per_day/)
  end

  it "redacts tool results in every provider format" do
    payload = {input: [{type: "function_call_output", call_id: "1", output: "Private"}],
               messages: [{role: :user, content: [{type: "tool_result", content: "Private"}, {type: "text", text: "Hi"}]}]}

    redacted = Catalyst::BotRequestPayloadRedactor.call(payload)

    expect(redacted.to_json).not_to include("Private")
    expect(redacted.dig("input", 0, "call_id")).to eq("1")
    expect(redacted.dig("messages", 0, "content", 1, "text")).to eq("Hi")
  end
end
