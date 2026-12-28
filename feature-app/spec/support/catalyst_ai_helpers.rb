module CatalystAiHelpers
  def stub_catalyst_ai(credentials: {}, env: {})
    allow(Rails.application.credentials).to receive(:dig).and_call_original
    %i[endpoint api_key transcription_endpoint transcription_api_key].each do |name|
      allow(Rails.application.credentials).to receive(:dig).with(:catalyst_ai, name).and_return(credentials[name])
    end
    stub_const("ENV", ENV.to_h.reject { |key, _| key.start_with?("CATALYST_AI_") }.merge(env))
  end
end

RSpec.configure { |config| config.include CatalystAiHelpers }
