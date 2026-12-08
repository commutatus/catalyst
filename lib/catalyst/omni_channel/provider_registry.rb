module Catalyst
  module OmniChannel
    class ProviderRegistry
      ADAPTERS = {
        postmark: "Catalyst::OmniChannel::Providers::PostmarkAdapter",
        twilio: "Catalyst::OmniChannel::Providers::TwilioAdapter"
      }.freeze

      class << self
        def resolve(provider_name)
          klass_name = ADAPTERS.fetch(provider_name.to_sym) do
            raise KeyError, "Unknown omni-channel provider: #{provider_name}"
          end
          klass_name.constantize
        end
      end
    end
  end
end
