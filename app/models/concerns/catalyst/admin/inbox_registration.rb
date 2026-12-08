module Catalyst
  module Admin
    module InboxRegistration
      extend ActiveSupport::Concern

      # Registration builds a Catalyst::Model, which reads the table's columns,
      # so it only happens for hosts that enabled omni-channel (and ran its
      # migration). Called from to_prepare, after deferred host configuration
      # is applied — gating in the class body would miss `enabled` whenever the
      # model loads before the host config does.
      def self.register!
        return unless Catalyst.config.omni_channel.enabled

        Catalyst::Conversation.include(self)
        Catalyst.initialize_pending_model(Catalyst::Conversation)
      end

      included do
        # Registered as a hidden Catalyst model so the Roles screen gets an
        # "Inbox" permission card that gates the omni-channel inbox — "Index"
        # grants view access and "Show" grants operate access (send, retry,
        # edit, drafts, member changes). The module deliberately isn't named
        # Catalyst::Conversation: that would shadow the model constant inside the
        # Catalyst namespace, where omni-channel code references it bare.
        catalyst do
          actions only: %i[index show]
          visible_on_sidebar false
          display_name "Inbox"
        end
      end
    end
  end
end
