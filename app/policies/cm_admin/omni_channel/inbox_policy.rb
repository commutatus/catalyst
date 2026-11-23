module CmAdmin
  module OmniChannel
    class InboxPolicy
      def initialize(user, record)
        @user = user
      end

      def show?
        return false unless CmAdmin.config.omni_channel.enabled

        Authorization.allowed?(:index)
      end
    end
  end
end
