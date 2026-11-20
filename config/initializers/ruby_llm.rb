require "ruby_llm"

RubyLLM.configure do |config|
  config.openrouter_api_key = Rails.application.credentials.dig(:catalyst_ai, :openrouter_api_key) || ENV["CATALYST_AI_OPENROUTER_API_KEY"]
end
