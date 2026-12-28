require "ruby_llm"

module Catalyst
  # Sends Catalyst AI requests to an OpenAI-compatible API other than OpenRouter (see Catalyst::AiEndpoint).
  class CustomEndpointProvider < RubyLLM::Provider
    class ChatCompletions < RubyLLM::Protocols::ChatCompletions
      # Many OpenAI-compatible servers reject RubyLLM's default "developer" role.
      def render_role(role) = role.to_s
    end

    protocol :chat_completions, ChatCompletions

    class << self
      def display_name = "Custom endpoint"

      def configuration_options = %i[custom_endpoint_api_base custom_endpoint_api_key]

      def configuration_requirements = %i[custom_endpoint_api_base]

      def assume_models_exist? = true
    end

    def api_base
      configured_api_base(:custom_endpoint_api_base, example: "https://llm.example.com/v1",
        endpoints: RubyLLM::Protocols::ChatCompletions::ENDPOINT_PATHS)
    end

    def headers
      key = config.custom_endpoint_api_key
      key.present? ? {"Authorization" => "Bearer #{key}"} : {}
    end
  end
end

RubyLLM::Provider.register :custom_endpoint, Catalyst::CustomEndpointProvider
