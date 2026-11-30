module Catalyst
  module OmniChannel
    class InboxPolicy
      def initialize(user, record)
        @user = user
      end

      def show?
        return false unless Catalyst.config.omni_channel.enabled

        Authorization.allowed?(:index)
      end
    end
  end
end
