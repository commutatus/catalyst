module Catalyst
  module OmniChannel
    class MembersController < BaseController
      def create
        conversation = Catalyst::Conversation.find(params[:conversation_id])
        identifiers = Array(params[:identifiers]).flat_map { |value| value.to_s.split(",") }.map(&:strip).reject(&:blank?)
        added = identifiers.reject { |identifier| conversation.participant_identifiers.include?(identifier) }
        added.each { |identifier| conversation.ct_conversation_participants.create_or_find_by!(identifier: identifier) }
        added.each { |identifier| conversation.post_system_event!(member_label(conversation, identifier), :added) }
        render_thread(conversation)
      end

      def destroy
        conversation = Catalyst::Conversation.find(params[:conversation_id])
        identifiers = Array(params[:identifiers].presence || params[:identifier]).map(&:to_s).compact_blank
        removed = conversation.ct_conversation_participants.where(identifier: identifiers).destroy_all
        removed.each { |participant| conversation.post_system_event!(member_label(conversation, participant.identifier), :removed) }
        render_thread(conversation)
      end

      private

      def render_thread(conversation)
        Broadcasts.thread_updated(conversation, conversation.channel)
        Broadcasts.list_updated
        render partial: "catalyst/omni_channel/inbox/thread", locals: thread_locals(conversation)
      end

      def member_label(conversation, identifier)
        contact = ContactLinker.link_for(conversation.channel, identifier)
        ContactLinker.display_name_for(contact, identifier)
      end
    end
  end
end
