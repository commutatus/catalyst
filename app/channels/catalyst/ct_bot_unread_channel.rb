module Catalyst
  class CtBotUnreadChannel < ActionCable::Channel::Base
    include UserBoundStream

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
        sign_stream(user.id)
      end
    end

    def subscribed
      data = stream_data
      data ? stream_from(self.class.broadcasting_for(data[:user_id])) : reject
    end
  end
end
