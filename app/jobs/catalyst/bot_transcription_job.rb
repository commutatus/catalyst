class Catalyst::BotTranscriptionJob < ApplicationJob
  ERROR_MESSAGE = "Couldn't transcribe the recording. Please try again.".freeze

  queue_as { Catalyst::PlatformSettings.fetch("catalyst-ai-queue", "default") }

  def perform(transcription_id)
    transcription = Catalyst::BotTranscription.find_by(id: transcription_id)
    return unless transcription

    Catalyst::CtBotTranscriptionService.call(transcription)
  rescue => e
    Catalyst.report_error(e)
    Rails.logger.error("Catalyst::BotTranscriptionJob failed: #{e.class} - #{e.message}")
    transcription&.update(status: :failed, error_message: e.message.truncate(255))
  ensure
    broadcast(transcription) if transcription
  end

  private

  def broadcast(transcription)
    result = transcription.success? ? {id: transcription.id, text: transcription.text} : {error: ERROR_MESSAGE}
    Catalyst::CtBotTranscriptionChannel.broadcast_result(transcription.user_id, transcription.request_id, **result)
  end
end
