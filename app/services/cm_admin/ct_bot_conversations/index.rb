module CmAdmin
  module CtBotConversations
    class Index < Base
      def call
        conversations.includes(ct_bot_messages: :rich_text_content).order(updated_at: :desc)
      end
    end
  end
end
