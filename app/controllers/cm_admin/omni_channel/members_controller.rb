module CmAdmin
  module OmniChannel
    class MembersController < BaseController
      def create
        conversation = CmConversation.find(params[:conversation_id])
        identifiers = Array(params[:identifiers]).map(&:strip).reject(&:blank?)
        added = identifiers.reject { |identifier| conversation.participants.include?(identifier) }
        conversation.update!(participants: conversation.participants + added)
        added.each { |identifier| conversation.post_system_event!(member_label(conversation, identifier), :added) }
        render_thread(conversation)
      end

      def destroy
        conversation = CmConversation.find(params[:conversation_id])
        identifier = params[:identifier].to_s
        conversation.update!(participants: conversation.participants - [identifier])
        conversation.post_system_event!(member_label(conversation, identifier), :removed)
        render_thread(conversation)
      end

      private

      def render_thread(conversation)
        Broadcasts.thread_updated(conversation, conversation.channel)
        Broadcasts.list_updated
        render partial: "cm_admin/omni_channel/inbox/thread", locals: thread_locals(conversation)
      end

      def member_label(conversation, identifier)
        contact = ContactLinker.link_for(conversation.channel, identifier)
        ContactLinker.display_name_for(contact, identifier)
      end
    end
  end
end
