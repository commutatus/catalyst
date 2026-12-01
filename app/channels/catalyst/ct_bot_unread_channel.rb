module Catalyst
  class CtBotUnreadChannel < ActionCable::Channel::Base
    class << self
      def unread_count(user_id)
        ::Catalyst::BotMessage.unread.joins(:ct_bot_conversation).where(ct_bot_conversations: {user_id:}).count
      end

      def broadcast_count(user_id)
        ActionCable.server.broadcast(broadcasting_for(user_id), {count: unread_count(user_id)})
      end

      def broadcasting_for(user_id)
        "catalyst:ct_bot_unread:#{user_id}"
      end

      def signed_stream(user)
        verifier.generate(user.id, expires_in: 24.hours)
      end

      def verifier
        Rails.application.message_verifier("catalyst/ct_bot_unread_channel")
      end
    end

    def subscribed
      user_id = self.class.verifier.verified(params[:stream])
      user_id ? stream_from(self.class.broadcasting_for(user_id)) : reject
    end
  end
end
