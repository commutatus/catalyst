module Catalyst
  class OmniChannelInboxPolicy
    def initialize(user, record)
      @user = user
    end

    def show?
      return false unless Catalyst.config.omni_channel.enabled

      OmniChannel::Authorization.allowed?(:index)
    end
  end
end
