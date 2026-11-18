module CmAdmin
  module OmniChannel
    module Broadcasts
      module_function

      def thread_updated(conversation, channel)
        return unless enabled?

        Turbo::StreamsChannel.broadcast_replace_to(
          "cm_conversation_#{conversation.id}",
          target: "cm_messages",
          content: BaseController.render(
            partial: "cm_admin/omni_channel/inbox/messages",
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
          "cm_omni_inbox",
          target: "cm_list_signal",
          content: BaseController.render(
            partial: "cm_admin/omni_channel/inbox/list_signal"
          )
        )
      end

      def enabled?
        defined?(Turbo::StreamsChannel) && CmAdmin.config.omni_channel.enabled &&
          CmAdmin.config.omni_channel.live_updates
      end
    end
  end
end
