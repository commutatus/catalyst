module Catalyst
  class CtBotTranscriptionChannel < ActionCable::Channel::Base
    include UserBoundStream

    class << self
      def broadcast_result(user_id, request_id, id: nil, text: nil, error: nil)
        ActionCable.server.broadcast(broadcasting_for(user_id), {request_id:, id:, text:, error:}.compact)
      end

      def broadcasting_for(user_id)
        "catalyst:ct_bot_transcription:#{user_id}"
      end

      def signed_stream(user)
        sign_stream(user.id)
      end
    end

    def subscribed
      data = stream_data
      data ? stream_from(self.class.broadcasting_for(data[:user_id])) : reject
    end
  end
end
