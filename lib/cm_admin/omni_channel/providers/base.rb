module CmAdmin
  module OmniChannel
    module Providers
      class Base
        InboundMessage = Struct.new(:provider_message_id, :from, :to, :subject, :body_text, :body_html,
          :attachments, :headers, :raw, keyword_init: true)

        def send_message(_message)
          raise NotImplementedError, "#{self.class.name} must implement #send_message"
        end

        def normalize_inbound(_payload)
          raise NotImplementedError, "#{self.class.name} must implement #normalize_inbound"
        end

        def webhook_authentic?(_request)
          raise NotImplementedError, "#{self.class.name} must implement #webhook_authentic?"
        end
      end
    end
  end
end
