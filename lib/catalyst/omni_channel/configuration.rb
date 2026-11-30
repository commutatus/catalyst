module Catalyst
  module OmniChannel
    class Configuration
      class ConfigurationError < StandardError; end
      attr_accessor :enabled, :channels, :providers, :default_provider, :sender_identities,
        :live_updates, :contact_linking, :reply_to_address, :webhook_base_url, :messaging_service_sid,
        :conversations_service_sid, :permission_model, :default_country_code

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
        @permission_model = nil
        @default_country_code = "+1"
      end

      def provider_for(channel)
        default_provider[channel.to_sym] || providers[channel.to_sym]&.keys&.first
      end

      # An explicit permission_model wins; otherwise a registered
      # Catalyst::Conversation anchors inbox access to its role-permission card.
      def effective_permission_model
        return permission_model.to_s if permission_model.present?

        "Catalyst::Conversation" if Catalyst::Model.find_by(name: "Catalyst::Conversation")
      end

      def sender_identities_for(channel)
        Array(sender_identities[channel.to_sym])
      end

      def identity_allowed?(channel, identifier)
        sender_identities_for(channel).any? do |identity|
          identity[:identifier].to_s.downcase.strip == identifier.to_s.downcase.strip
        end
      end

      # Fail fast at boot instead of on the first send: every enabled channel
      # needs a resolvable provider, a configured default, and at least one
      # sender identity.
      def validate!
        return unless enabled

        channels.each do |channel|
          provider = provider_for(channel)
          if provider.blank?
            raise ConfigurationError, "omni_channel: no provider configured for enabled channel #{channel}"
          end

          Catalyst::OmniChannel::ProviderRegistry.resolve(provider)
          unless (providers[channel.to_sym] || {}).key?(provider.to_sym)
            raise ConfigurationError, "omni_channel: default provider #{provider} for #{channel} is not listed in providers"
          end

          if sender_identities_for(channel).empty?
            raise ConfigurationError, "omni_channel: no sender identity configured for enabled channel #{channel}"
          end
        end
      end
    end
  end
end
