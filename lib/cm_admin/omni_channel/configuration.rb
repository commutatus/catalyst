module CmAdmin
  module OmniChannel
    class Configuration
      attr_accessor :enabled, :channels, :providers, :default_provider, :sender_identities,
        :live_updates, :contact_linking, :reply_to_address, :webhook_base_url, :messaging_service_sid,
        :conversations_service_sid, :default_country_code

      def initialize
        @enabled = false
        @channels = %i[email whatsapp sms]
        @providers = {}
        @default_provider = {}
        @sender_identities = {}
        @live_updates = true
        @contact_linking = {models: [], email_fields: [:email], phone_fields: [:phone_number]}
        @reply_to_address = nil
        @webhook_base_url = nil
        @messaging_service_sid = nil
        @conversations_service_sid = nil
        @default_country_code = "+1"
      end

      def provider_for(channel)
        default_provider[channel.to_sym] || providers[channel.to_sym]&.keys&.first
      end

      def sender_identities_for(channel)
        Array(sender_identities[channel.to_sym])
      end

      def identity_allowed?(channel, identifier)
        sender_identities_for(channel).any? do |identity|
          identity[:identifier].to_s.downcase.strip == identifier.to_s.downcase.strip
        end
      end
    end
  end
end
