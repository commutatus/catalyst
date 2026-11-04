module CmAdmin
  module Actions
    module CtBotConversations
      class MarkRead < Actions::Base
        def call
          ct_bot_conversation.ct_bot_messages.unread.update_all(read: true)
          CmAdmin::CtBotUnreadChannel.broadcast_count(Current.user.id)
          head(:no_content)
        end
      end
    end
  end
end
