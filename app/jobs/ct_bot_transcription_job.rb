class CtBotTranscriptionJob < ApplicationJob
  ERROR_MESSAGE = "Couldn't transcribe the recording. Please try again.".freeze

  queue_as { CmAdmin::PlatformSettings.fetch("ct-bot-queue", "default") }

  def perform(transcription_id)
    transcription = CtBotTranscription.find_by(id: transcription_id)
    return unless transcription

    CmAdmin::CtBotTranscriptionService.call(transcription)
  rescue => e
    Rails.error.report(e, handled: true, source: "cm_admin")
    Rails.logger.error("CtBotTranscriptionJob failed: #{e.class} - #{e.message}")
    transcription&.update(status: :failed, error_message: e.message.truncate(255))
  ensure
    broadcast(transcription) if transcription
  end

  private

  def broadcast(transcription)
    result = transcription.success? ? {id: transcription.id, text: transcription.text} : {error: ERROR_MESSAGE}
    CmAdmin::CtBotTranscriptionChannel.broadcast_result(transcription.user_id, transcription.request_id, **result)
  end
end
