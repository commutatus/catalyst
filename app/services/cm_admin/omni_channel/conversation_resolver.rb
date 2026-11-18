module CmAdmin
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

          message = CmMessage.where(provider: :postmark, provider_message_id: message_ids)
            .or(CmMessage.where("metadata->>'message_id_header' IN (?)", message_ids))
            .order(:created_at).last
          message&.conversation
        end

        # SMS threading contract: one thread per (channel, identifier) pair,
        # enforced by a unique index. Twilio delivers From in E.164.
        def resolve_sms(inbound_message)
          return if inbound_message.from.blank?

          CmConversation.for_identifier(:sms, inbound_message.from).recent.first
        end
      end
    end
  end
end
