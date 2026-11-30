module Catalyst
  module OmniChannel
    module Broadcasts
      module_function

      def thread_updated(conversation, channel)
        return unless enabled?

        Turbo::StreamsChannel.broadcast_replace_to(
          "ct_conversation_#{conversation.id}",
          target: "ct_messages",
          content: BaseController.render(
            partial: "catalyst/omni_channel/inbox/messages",
            locals: {conversation: conversation,
                     messages: conversation.thread_messages(channel)}
          )
        )
      end

      def list_updated
        return unless enabled?

        # A shared stream can't know each viewer's active filter, so push a
        # signal instead of rows — every client reloads the list frame with
        # its own channel/search params (see omni-inbox-list controller).
        Turbo::StreamsChannel.broadcast_replace_to(
          "ct_omni_inbox",
          target: "cm_list_signal",
          content: BaseController.render(
            partial: "catalyst/omni_channel/inbox/list_signal"
          )
        )
        broadcast_nav_unread_signal
      end

      # The nav badge count is per agent, so like the list we push a signal on
      # the shared stream and each client refetches its own badge (see the
      # omni-nav-badge controller).
      def broadcast_nav_unread_signal
        Turbo::StreamsChannel.broadcast_replace_to(
          "ct_omni_inbox",
          target: "cm_nav_unread_signal",
          content: BaseController.render(
            partial: "catalyst/omni_channel/inbox/nav_unread_signal"
          )
        )
      end

      def enabled?
        defined?(Turbo::StreamsChannel) && Catalyst.config.omni_channel.enabled &&
          Catalyst.config.omni_channel.live_updates
      end
    end
  end
end
