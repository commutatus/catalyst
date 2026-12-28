module Catalyst
  # An OpenAI-compatible API used by Catalyst AI, with its URL and key from credentials or the environment.
  # The chat URL can also be set in platform settings, which are used first.
  class AiEndpoint
    OPENROUTER_URL = "https://openrouter.ai/api/v1".freeze
    CHAT_SETTING_SLUG = "catalyst-ai-endpoint".freeze

    class << self
      def chat = new(:endpoint, :api_key, setting_slug: CHAT_SETTING_SLUG)

      def transcription = new(:transcription_endpoint, :transcription_api_key)
    end

    def initialize(url_name, api_key_name, setting_slug: nil)
      @url_name = url_name
      @api_key_name = api_key_name
      @setting_slug = setting_slug
    end

    def url = (platform_setting || setting(@url_name) || OPENROUTER_URL).chomp("/")

    def api_key = setting(@api_key_name)

    def openrouter? = url == OPENROUTER_URL

    def provider = openrouter? ? :openrouter : :custom_endpoint

    def configured? = !openrouter? || api_key.present?

    def apply_to(config)
      config.openrouter_api_key = (api_key if openrouter?)
      config.custom_endpoint_api_base = (url unless openrouter?)
      config.custom_endpoint_api_key = (api_key unless openrouter?)
    end

    private

    def platform_setting = @setting_slug && Catalyst::PlatformSettings.fetch(@setting_slug, nil)

    def setting(name)
      Rails.application.credentials.dig(:catalyst_ai, name).presence || ENV["CATALYST_AI_#{name.upcase}"].presence
    end
  end
end
