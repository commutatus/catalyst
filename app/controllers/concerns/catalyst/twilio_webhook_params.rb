module Catalyst
  module TwilioWebhookParams
    extend ActiveSupport::Concern

    private

    def twilio_media_keys
      Array(0..9).flat_map { |index| [:"MediaUrl#{index}", :"MediaContentType#{index}"] }
    end

    def twilio_adapter
      @twilio_adapter ||= Catalyst::OmniChannel::ProviderRegistry.resolve(:twilio).new
    end
  end
end
