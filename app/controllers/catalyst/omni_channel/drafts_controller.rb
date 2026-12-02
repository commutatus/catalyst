module Catalyst
  module OmniChannel
    class DraftsController < BaseController
      def show
        conversation = params[:conversation_id] ? Catalyst::Conversation.find(params[:conversation_id]) : nil
        channel = params[:channel].presence || conversation&.channel || :email
        draft = Catalyst::MessageDraft.find_by(user: ::Current.user, channel: channel, conversation: conversation)
        render json: {draft: draft&.slice(:subject, :body, :to_identifiers, :cc, :bcc, :attachment_data)}
      end

      def upsert
        draft = Catalyst::MessageDraft.upsert_for!(user: ::Current.user, channel: params[:channel],
          conversation: conversation, attributes: draft_params)
        render json: {id: draft.id}
      rescue ActiveRecord::RecordNotUnique
        @upsert_retries ||= 0
        raise if (@upsert_retries += 1) > 1

        retry
      end

      private

      def conversation
        @conversation ||= params[:conversation_id] ? Catalyst::Conversation.find(params[:conversation_id]) : nil
      end

      def draft_params
        permitted = params.permit(:subject, :body, cc: [], bcc: [], attachment_signed_ids: []).to_h
        permitted["cc"] = Catalyst::Utils.normalize_identifiers(permitted["cc"])
        permitted["bcc"] = Catalyst::Utils.normalize_identifiers(permitted["bcc"])
        permitted["to_identifiers"] = Catalyst::Utils.normalize_identifiers(Array(params[:to]))
        permitted["attachment_data"] = attachment_data_for(permitted.delete("attachment_signed_ids"))
        permitted
      end

      def attachment_data_for(signed_ids)
        Array(signed_ids).filter_map do |signed_id|
          blob = begin
            ActiveStorage::Blob.find_signed(signed_id)
          rescue ActiveStorage::Blob::InvalidSignedId, ActiveRecord::RecordNotFound
            next
          end
          {signed_id: signed_id, filename: blob.filename.to_s}
        end
      end
    end
  end
end
