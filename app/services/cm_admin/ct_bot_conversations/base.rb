module CmAdmin
  module CtBotConversations
    class Base
      def self.call(**)
        new(**).call
      end

      def initialize(user:)
        @user = user
      end

      private

      attr_reader :user

      def conversations
        ::CtBotConversation.where(user:)
      end
    end
  end
end
