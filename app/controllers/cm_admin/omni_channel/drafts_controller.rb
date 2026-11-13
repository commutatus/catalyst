module CmAdmin
  module OmniChannel
    class DraftsController < BaseController
      def show
        conversation = params[:conversation_id] ? CmConversation.find(params[:conversation_id]) : nil
        draft = CmMessageDraft.find_by(user: Current.user, channel: params[:channel], conversation: conversation)
        render json: {draft: draft&.slice(:subject, :body, :to_identifiers, :cc, :bcc, :attachment_data)}
      end

      def upsert
        draft = CmMessageDraft.upsert_for!(user: Current.user, channel: params[:channel],
          conversation: conversation, attributes: draft_params)
        render json: {id: draft.id}
      end

      private

      def conversation
        @conversation ||= params[:conversation_id] ? CmConversation.find(params[:conversation_id]) : nil
      end

      def draft_params
        permitted = params.permit(:subject, :body, cc: [], bcc: []).to_h
        permitted["to_identifiers"] = Array(params[:to]) if params.key?(:to)
        permitted
      end
    end
  end
end
