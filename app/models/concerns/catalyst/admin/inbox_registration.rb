module Catalyst
  module Admin
    module InboxRegistration
      extend ActiveSupport::Concern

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
