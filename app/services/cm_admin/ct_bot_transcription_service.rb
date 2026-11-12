module CmAdmin
  class CtBotTranscriptionService
    DEFAULT_MODEL = "openai/gpt-transcribe".freeze
    PROVIDER = :openrouter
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
      Current.user = transcription.user
      result = transcription.audio.open { |file| transcribe(file.path) }
      track_cost(result)
      text = result.text.to_s.strip
      return transcription.update!(status: :failed, error_message: NO_SPEECH_MESSAGE) if text.blank?

      transcription.update!(status: :success, text:, error_message: nil)
    end

    private

    def transcribe(path)
      RubyLLM.transcribe(
        path,
        model: transcription_model,
        provider: PROVIDER,
        assume_model_exists: true,
        owner: transcription,
        provider_options: {input_audio: {format: self.class.audio_format(transcription.audio.content_type)}}
      )
    end

    def transcription_model
      CmAdmin::PlatformSettings.fetch("ct-bot-transcription-model", DEFAULT_MODEL)
    end

    def track_cost(result)
      result.ruby_llm_usage_entries.each do |entry|
        transcription.cost_trackings.create!(
          provider: entry.provider,
          model: entry.model,
          input_tokens: entry.tokens.input || 0,
          output_tokens: entry.tokens.output || 0,
          cache_read_tokens: entry.tokens.cache_read || 0,
          thinking_tokens: entry.tokens.thinking || 0,
          total_cost_cents: (entry.cost.total || 0) * 100,
          details: entry_details(entry, result)
        )
      end
    rescue => e
      Rails.logger.error("CmAdmin::CtBotTranscriptionService cost tracking failed: #{e.class} - #{e.message}")
      CmAdmin.report_error(e)
    end

    def entry_details(entry, result)
      {
        operation: entry.operation,
        status: entry.status,
        audio_seconds: entry.tokens.audio_seconds,
        language: result.language,
        duration: result.duration
      }.compact
    end
  end
end
