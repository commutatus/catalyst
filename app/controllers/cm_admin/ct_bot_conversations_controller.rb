module CmAdmin
  class CtBotConversationsController < ApplicationController
    include Pagy::Backend
    include CatalystAgentAccess

    helper ::LocalTimeHelper

    PER_PAGE = 20

    def index
      pagy, conversations = pagy(CtBotConversations::Index.call(user: Current.user), items: PER_PAGE)
      back_path = ct_bot_conversation_path(params[:conversation_id]) if params[:conversation_id].present?
      render partial: "cm_admin/chat_widget/history", locals: {conversations:, pagy:, back_path:}
    end

    def new
      render partial: "cm_admin/chat_widget/chat", locals: {conversation: nil, messages: [], pagy: nil}
    end

    def show
      result = CtBotConversations::Show.call(user: Current.user, id: params[:id])
      pagy, messages = pagy(result.messages, items: PER_PAGE)
      render partial: "cm_admin/chat_widget/chat",
        locals: {conversation: result.conversation, messages: messages.reverse, pagy:}
    end

    def create
      conversation = CtBotConversations::Create.call(user: Current.user, message_params:)

      if conversation.persisted?
        redirect_to ct_bot_conversation_path(conversation), status: :see_other
      else
        redirect_to new_ct_bot_conversation_path, status: :see_other
      end
    end

    def mark_read
      CtBotConversations::MarkRead.call(user: Current.user, id: params[:id])
      head :no_content
    end

    private

    def message_params
      params.require(:ct_bot_message).permit(:content, files: [], ct_bot_transcription_ids: [])
    end
  end
end
