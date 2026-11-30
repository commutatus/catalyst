module CmAdmin
  module TwilioWebhookParams
    extend ActiveSupport::Concern

    private

    def twilio_media_keys
      Array(0..9).flat_map { |index| [:"MediaUrl#{index}", :"MediaContentType#{index}"] }
    end

    def twilio_adapter
      @twilio_adapter ||= CmAdmin::OmniChannel::ProviderRegistry.resolve(:twilio).new
    end
  end
end
