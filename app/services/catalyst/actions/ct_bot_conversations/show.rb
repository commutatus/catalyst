module Catalyst
  module Actions
    module CtBotConversations
      class Show < Actions::Base
        def call
          pagy, messages = pagy(ct_bot_messages, items: PER_PAGE)
          respond(html: {partial: "catalyst/chat_widget/chat",
                         locals: {conversation: ct_bot_conversation, messages: messages.reverse, pagy:}})
        end

        private

        def ct_bot_messages
          ct_bot_conversation.ct_bot_messages.visible.with_rich_text_content.with_attached_attachments
            .includes(:ct_bot_artifacts).reorder(created_at: :desc, id: :desc)
        end
      end
    end
  end
end
