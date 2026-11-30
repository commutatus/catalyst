module Catalyst
  class CtBotTranscriptionChannel < ActionCable::Channel::Base
    class << self
      def broadcast_result(user_id, request_id, id: nil, text: nil, error: nil)
        ActionCable.server.broadcast(broadcasting_for(user_id), {request_id:, id:, text:, error:}.compact)
      end

      def broadcasting_for(user_id)
        "catalyst:ct_bot_transcription:#{user_id}"
      end

      def signed_stream(user)
        verifier.generate(user.id, expires_in: 24.hours)
      end

      def verifier
        Rails.application.message_verifier("catalyst/ct_bot_transcription_channel")
      end
    end

    def subscribed
      user_id = self.class.verifier.verified(params[:stream])
      user_id ? stream_from(self.class.broadcasting_for(user_id)) : reject
    end
  end
end
