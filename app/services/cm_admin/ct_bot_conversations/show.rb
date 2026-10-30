module CmAdmin
  module CtBotConversations
    class Show < Base
      Result = Struct.new(:conversation, :messages)

      def initialize(user:, id:)
        super(user:)
        @id = id
      end

      def call
        Result.new(conversation, messages)
      end

      private

      def conversation
        @conversation ||= conversations.find(@id)
      end

      def messages
        conversation.ct_bot_messages.with_rich_text_content.with_attached_files
          .includes(:ct_bot_artifacts).order(created_at: :desc)
      end
    end
  end
end
