module Catalyst
  module OmniChannel
    class ConversationResolver
      class << self
        # Email threading contract: headers identify the thread; fresh emails
        # always start a new conversation. Returns the resolved conversation
        # or nil (caller creates a fresh one).
        def resolve_email(inbound_message)
          headers = inbound_message.headers || {}
          message_ids = [headers["in-reply-to"], *headers["references"].to_s.split(/\s+/)]
            .map { |value| value.to_s.delete("<>").strip }.reject(&:blank?).uniq
          return if message_ids.empty?

          message = Catalyst::Message.where(provider: :postmark, provider_message_id: message_ids)
            .or(Catalyst::Message.where("metadata->>'message_id_header' IN (?)", message_ids))
            .order(:created_at).last
          message&.conversation
        end

        # SMS threading contract: one thread per (sender, endpoint) pair,
        # enforced by a unique index. Twilio delivers From in E.164 and To as
        # the receiving business number.
        def resolve_sms(inbound_message)
          return if inbound_message.from.blank?

          scope = Catalyst::Conversation.for_identifier(:sms, inbound_message.from)
          sender = Array(inbound_message.to).first.presence
          scope = scope.where(sender_identifier: sender) if sender.present?
          scope.recent.first
        end
      end
    end
  end
end
