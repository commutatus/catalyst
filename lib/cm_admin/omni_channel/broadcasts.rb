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

        Turbo::StreamsChannel.broadcast_replace_to(
          "cm_omni_inbox",
          target: "cm_conversation_rows",
          content: BaseController.render(
            partial: "cm_admin/omni_channel/inbox/conversation_rows",
            locals: {rows: ConversationList.rows}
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
