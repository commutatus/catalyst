module CmAdmin
  module Actions
    module CtBotTranscriptions
      class Create < Actions::Base
        ERROR_MESSAGE = "Couldn't transcribe the recording. Please try again.".freeze

        def call
          return error_response("Invalid request.", :unprocessable_content) unless params[:audio].respond_to?(:tempfile)

          transcription = ::CtBotTranscription.new(user: Current.user, ct_bot_conversation:,
            audio: params[:audio], request_id: params[:request_id].to_s)
          unless transcription.save
            return error_response(transcription.errors.full_messages.to_sentence, :unprocessable_content)
          end

          respond(json: {json: {id: transcription.id, request_id: transcription.request_id}, status: :accepted})
        rescue => e
          Rails.error.report(e, handled: true, source: "cm_admin")
          Rails.logger.error("CtBotTranscriptions::Create failed: #{e.class} - #{e.message}")
          error_response(ERROR_MESSAGE, :bad_gateway)
        end

        private

        def ct_bot_conversation
          return if params[:ct_bot_conversation_id].blank?

          @ct_bot_conversation ||= ct_bot_conversations.find_by(id: params[:ct_bot_conversation_id])
        end

        def error_response(message, status)
          respond(json: {json: {error: message}, status:})
        end
      end
    end
  end
end
