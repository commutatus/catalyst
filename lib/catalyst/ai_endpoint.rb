module Catalyst
  # An OpenAI-compatible API used by Catalyst AI, with its key from credentials or the environment.
  # The URL comes from platform settings, then credentials, then the environment.
  class AiEndpoint
    OPENROUTER_URL = "https://openrouter.ai/api/v1".freeze
    SETTING_SLUGS = [
      CHAT_SETTING_SLUG = "catalyst-ai-endpoint".freeze,
      TRANSCRIPTION_SETTING_SLUG = "catalyst-ai-transcription-endpoint".freeze
    ].freeze

    class << self
      def chat = new(CHAT_SETTING_SLUG, :endpoint, :api_key)

      def transcription = new(TRANSCRIPTION_SETTING_SLUG, :transcription_endpoint, :transcription_api_key)
    end

    def initialize(setting_slug, url_name, api_key_name)
      @setting_slug = setting_slug
      @url_name = url_name
      @api_key_name = api_key_name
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

    def platform_setting = Catalyst::PlatformSettings.fetch(@setting_slug, nil)

    def setting(name)
      Rails.application.credentials.dig(:catalyst_ai, name).presence || ENV["CATALYST_AI_#{name.upcase}"].presence
    end
  end
end
