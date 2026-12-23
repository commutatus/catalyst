module Catalyst
  module Actions
    module CtBotConversations
      class Index < Actions::Base
        def call
          pagy, conversations = pagy(:offset, ct_bot_conversations
            .includes(ct_bot_messages: :rich_text_content).order(updated_at: :desc), limit: PER_PAGE)
          back_path = catalyst.ct_bot_conversation_path(params[:conversation_id]) if params[:conversation_id].present?
          respond(html: {partial: "catalyst/chat_widget/history", locals: {conversations:, pagy:, back_path:}})
        end
      end
    end
  end
end
