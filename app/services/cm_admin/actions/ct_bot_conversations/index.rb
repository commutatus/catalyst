module CmAdmin
  module Actions
    module CtBotConversations
      class Index < Actions::Base
        def call
          pagy, conversations = pagy(ct_bot_conversations
            .includes(ct_bot_messages: :rich_text_content).order(updated_at: :desc), items: PER_PAGE)
          back_path = cm_admin.ct_bot_conversation_path(params[:conversation_id]) if params[:conversation_id].present?
          respond(html: {partial: "cm_admin/chat_widget/history", locals: {conversations:, pagy:, back_path:}})
        end
      end
    end
  end
end
