require "ruby_llm"
require "catalyst/ai_endpoint"
require "catalyst/custom_endpoint_provider"

RubyLLM.configure { |config| Catalyst::AiEndpoint.chat.apply_to(config) }
