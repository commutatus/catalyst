module Catalyst
  class CtBotTranscriptionService
    DEFAULT_MODEL = "openai/gpt-transcribe".freeze
    NO_SPEECH_MESSAGE = "No speech detected.".freeze

    attr_reader :transcription

    def self.call(transcription)
      new(transcription).call
    end

    def self.audio_format(content_type)
      mime_type = content_type.to_s.split(";").first.to_s.strip
      return nil unless mime_type.start_with?("audio/")

      {"mp4" => "m4a", "x-m4a" => "m4a", "mpeg" => "mp3", "x-wav" => "wav", "wave" => "wav",
       "x-pn-wav" => "wav"}
        .fetch(mime_type.split("/").last, mime_type.split("/").last)
    end

    def initialize(transcription)
      @transcription = transcription
    end

    def call
      ::Current.user = transcription.user
      result = transcription.audio.open { |file| transcribe(file.path) }
      text = result.text.to_s.strip
      return transcription.update!(status: :failed, error_message: NO_SPEECH_MESSAGE) if text.blank?

      transcription.update!(status: :success, text:, error_message: nil)
    end

    private

    def transcribe(path)
      endpoint = Catalyst::AiEndpoint.transcription
      RubyLLM.context { |config| endpoint.apply_to(config) }.transcribe(
        path,
        model: transcription_model,
        provider: endpoint.provider,
        assume_model_exists: true,
        owner: transcription,
        provider_options: endpoint.openrouter? ? {input_audio: {format: audio_format}} : {}
      )
    end

    def audio_format = self.class.audio_format(transcription.audio.content_type)

    def transcription_model
      Catalyst::PlatformSettings.fetch("catalyst-ai-transcription-model", DEFAULT_MODEL)
    end
  end
end
