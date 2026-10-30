module CmAdmin
  module CtBotArtifacts
    class Answer < CtBotConversations::Base
      def initialize(user:, conversation_id:, id:, selected:)
        super(user:)
        @conversation_id = conversation_id
        @id = id
        @selected = selected
      end

      def call
        conversation.ct_bot_artifacts.question.find(@id).answer!(@selected)
        conversation
      end

      private

      def conversation
        @conversation ||= conversations.find(@conversation_id)
      end
    end
  end
end
