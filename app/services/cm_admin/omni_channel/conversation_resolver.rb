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
      end
    end
  end
end
