module CmAdmin
  module OmniChannel
    module Providers
      class TwilioAdapter < Base
        def send_message(message)
          if message.conversation.is_group?
            send_group_message(message)
          else
            send_direct_message(message)
          end
        end

        def normalize_inbound(payload)
          InboundMessage.new(
            provider_message_id: payload["MessageSid"] || payload["SmsMessageSid"],
            from: payload["From"],
            to: [payload["To"]].compact_blank,
            subject: nil,
            body_text: payload["Body"].presence,
            body_html: nil,
            attachments: inbound_media(payload),
            headers: {},
            raw: payload
          )
        end

        def webhook_authentic?(request, webhook_path: "twilio")
          auth_token = Rails.application.credentials.dig(:twilio, :auth_token)
          return false if auth_token.blank?

          signature = request.headers["X-Twilio-Signature"].to_s
          validator = Twilio::Security::RequestValidator.new(auth_token)
          return true if validator.validate(request.original_url, request.POST, signature)

          # Behind a TLS-terminating proxy the app sees http:// while Twilio
          # signed the public https:// URL; retry against the configured base.
          base = CmAdmin.config.omni_channel.webhook_base_url
          return false if base.blank?

          validator.validate(webhook_url(webhook_path, base: base), request.POST, signature)
        end

        def download_media(url)
          uri = URI(url)
          request = Net::HTTP::Get.new(uri)
          request.basic_auth(account_sid, auth_token)
          http = Net::HTTP.new(uri.host, uri.port)
          http.use_ssl = uri.scheme == "https"
          http.open_timeout = 10
          http.read_timeout = 30
          response = http.request(request)
          response.body if response.is_a?(Net::HTTPSuccess)
        end

        def fetch_message_status(provider_message_id)
          client.messages(provider_message_id).fetch.status
        end

        private

        def send_direct_message(message)
          to = Array(message.to_identifiers).map { |identifier| identifier.to_s.strip }.reject(&:blank?).first
          raise ArgumentError, "Twilio message requires a recipient" if to.blank?

          params = {to: to, body: sms_body(message)}
          if messaging_service_sid.present?
            params[:messaging_service_sid] = messaging_service_sid
          else
            params[:from] = message.from_identifier
          end
          params[:status_callback] = status_callback_url if status_callback_url.present?
          media_urls = outbound_media_urls(message)
          params[:media_url] = media_urls if media_urls.present?

          twilio_message = client.messages.create(**params)
          message.update!(provider_message_id: twilio_message.sid)
          message.apply_status!(:sent) if params[:status_callback].blank?
        end

        # Group threads go through Twilio Conversations: every member receives
        # an individual SMS from the business number, and each member's reply is
        # delivered to all participants, so members see each other's messages.
        def send_group_message(message)
          conversation = message.conversation
          twilio_conversation = ensure_twilio_conversation(conversation, proxy_address: message.from_identifier)

          params = {body: sms_body(message)}
          params[:author] = message.from_identifier if message.from_identifier.present?
          media_urls = outbound_media_urls(message)
          params[:media_url] = media_urls if media_urls.present?

          twilio_message = twilio_conversation.messages.create(**params)
          message.update!(provider_message_id: twilio_message.sid)
          message.apply_status!(:sent)
        end

        def ensure_twilio_conversation(conversation, proxy_address: nil)
          members = conversation.participant_identifiers.map { |identifier| identifier.to_s.strip }.reject(&:blank?)
          unless conversation.provider_conversation_sid.present?
            twilio_conversation = conversations.create(friendly_name: conversation.display_label[0, 34])
            members.each { |number| add_twilio_participant(twilio_conversation, number, proxy_address) }
            conversation.update!(provider_conversation_sid: twilio_conversation.sid)
            return twilio_conversation
          end

          twilio_conversation = twilio_conversation(conversation.provider_conversation_sid)
          sync_twilio_participants(twilio_conversation, members, proxy_address)
          twilio_conversation
        end

        def sync_twilio_participants(twilio_conversation, members, proxy_address)
          current = twilio_conversation.participants.list.filter_map do |participant|
            binding = participant.messaging_binding
            address = binding.is_a?(Hash) ? binding["address"] : nil
            [participant.sid, address] if address.present?
          end
          current.each do |sid, address|
            twilio_conversation.participants(sid).delete unless members.include?(address)
          end
          (members - current.map(&:last)).each do |number|
            add_twilio_participant(twilio_conversation, number, proxy_address)
          end
        end

        def add_twilio_participant(twilio_conversation, number, proxy_address)
          binding_params = {messaging_binding_address: number}
          binding_params[:messaging_binding_proxy_address] = proxy_address if proxy_address.present?
          twilio_conversation.participants.create(**binding_params)
        end

        def twilio_conversation(conversation_sid)
          service_sid = CmAdmin.config.omni_channel.conversations_service_sid.presence
          if service_sid.present?
            client.conversations.v1.services(service_sid).conversations(conversation_sid).fetch
          else
            client.conversations.v1.conversations(conversation_sid).fetch
          end
        end

        def conversations
          service_sid = CmAdmin.config.omni_channel.conversations_service_sid.presence
          if service_sid.present?
            client.conversations.v1.services(service_sid).conversations
          else
            client.conversations.v1.conversations
          end
        end

        def sms_body(message)
          message.body_text.presence ||
            (message.body_html.present? ? ActionText::Content.new(message.body_html).to_plain_text.strip : nil)
        end

        def outbound_media_urls(message)
          base = CmAdmin.config.omni_channel.webhook_base_url
          attachments = message.ct_message_attachments.select(&:downloaded?)
          if attachments.present? && base.blank?
            raise ArgumentError,
              "omni_channel.webhook_base_url must be configured to send SMS/MMS media — the message would otherwise go out without its attachments"
          end
          return if base.blank?

          attachments.filter_map do |attachment|
            blob = attachment.attachment.blob
            Rails.application.routes.url_helpers.rails_service_blob_proxy_url(blob.signed_id,
              twilio_safe_filename(blob), host: base, disposition: "inline")
          end
        end

        def twilio_safe_filename(blob)
          name = blob.filename.to_s
          ext = File.extname(name)
          stem = File.basename(name, ext).gsub(/[^A-Za-z0-9_-]/, "_")[0, 15]
          "#{stem}#{ext.downcase[0, 5]}"
        end

        def inbound_media(payload)
          count = payload["NumMedia"].to_i
          Array(0...count).map do |index|
            url = payload["MediaUrl#{index}"]
            next if url.blank?

            {filename: nil, content_type: payload["MediaContentType#{index}"], url: url}
          end.compact
        end

        def status_callback_url
          webhook_url("twilio", base: CmAdmin.config.omni_channel.webhook_base_url)
        end

        def webhook_url(path, base:)
          base = base.to_s.delete_suffix("/")
          return if base.blank?

          "#{base}#{CmAdmin::Engine.mount_path}/webhooks/#{path}"
        end

        def messaging_service_sid
          CmAdmin.config.omni_channel.messaging_service_sid.presence
        end

        def client
          Twilio::REST::Client.new(account_sid, auth_token)
        end

        def account_sid
          Rails.application.credentials.dig(:twilio, :account_sid)
        end

        def auth_token
          Rails.application.credentials.dig(:twilio, :auth_token)
        end
      end
    end
  end
end
