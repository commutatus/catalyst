module CmAdmin
  module CtBotConversations
    class MarkRead < Base
      def initialize(user:, id:)
        super(user:)
        @id = id
      end

      def call
        conversations.find(@id).ct_bot_messages.unread.update_all(read: true)
        CmAdmin::CtBotUnreadChannel.broadcast_count(user.id)
      end
    end
  end
end
