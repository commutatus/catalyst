require "ruby_llm"
require "catalyst/custom_endpoint_provider"

RubyLLM.configure do |config|
  config.openrouter_api_key = Rails.application.credentials.dig(:catalyst_ai, :openrouter_api_key) || ENV["CATALYST_AI_OPENROUTER_API_KEY"]
  config.custom_endpoint_api_key = Rails.application.credentials.dig(:catalyst_ai, :custom_endpoint_api_key) || ENV["CATALYST_AI_CUSTOM_ENDPOINT_API_KEY"]
end
