require "ruby_llm"

module Catalyst
  # Sends Catalyst AI chats to the OpenAI-compatible API set in the CT Bot Endpoint platform setting.
  class CustomEndpointProvider < RubyLLM::Provider
    SETTING_SLUG = "ct-bot-endpoint".freeze

    class ChatCompletions < RubyLLM::Protocols::ChatCompletions
      # Many OpenAI-compatible servers reject RubyLLM's default "developer" role.
      def render_role(role) = role.to_s
    end

    protocol :chat_completions, ChatCompletions

    class << self
      def url = Catalyst::PlatformSettings.fetch(SETTING_SLUG, nil)

      def display_name = "Custom endpoint"

      def configuration_options = %i[custom_endpoint_api_key]

      def assume_models_exist? = true
    end

    def api_base
      self.class.url || raise(RubyLLM::ConfigurationError, "The CT Bot Endpoint platform setting is blank")
    end

    def headers
      key = config.custom_endpoint_api_key
      key.present? ? {"Authorization" => "Bearer #{key}"} : {}
    end
  end
end

RubyLLM::Provider.register :custom_endpoint, Catalyst::CustomEndpointProvider
