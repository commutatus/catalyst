module CmAdmin
  class CtBotTranscriptionsController < ApplicationController
    include CatalystAgentAccess

    ERROR_MESSAGE = "Couldn't transcribe the recording. Please try again.".freeze

    def create
      return render_error("Invalid request.", :unprocessable_content) unless params[:audio].respond_to?(:tempfile)

      transcription = ::CtBotTranscription.new(user: Current.user, ct_bot_conversation: conversation,
        audio: params[:audio], request_id: params[:request_id].to_s)
      return render_error(transcription.errors.full_messages.to_sentence, :unprocessable_content) unless transcription.save

      render json: {id: transcription.id, request_id: transcription.request_id}, status: :accepted
    rescue => e
      Airbrake.notify(e) if defined?(Airbrake)
      Rails.logger.error("CtBotTranscriptionsController failed: #{e.class} - #{e.message}")
      render_error(ERROR_MESSAGE, :bad_gateway)
    end

    private

    def conversation
      return if params[:ct_bot_conversation_id].blank?

      ::CtBotConversation.where(user: Current.user).find_by(id: params[:ct_bot_conversation_id])
    end

    def render_error(message, status)
      render json: {error: message}, status:
    end
  end
end
