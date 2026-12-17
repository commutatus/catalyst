require "rails_helper"

RSpec.describe "Filtered parameters" do
  let(:filter) { ActiveSupport::ParameterFilter.new(Catalyst::Engine::FILTERED_PARAMETERS) }

  it "are added to the host app's configuration" do
    app_filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    expect(app_filter.filter("code" => "value", "code_verifier" => "value", "country_code" => "IN"))
      .to eq("code" => "[FILTERED]", "code_verifier" => "[FILTERED]", "country_code" => "IN")
  end

  %w[otp code code_verifier client_secret token access_token refresh_token project_key].each do |name|
    it "hides #{name}" do
      expect(filter.filter(name => "value")).to eq(name => "[FILTERED]")
    end
  end

  it "hides a token nested in other parameters" do
    expect(filter.filter("auth" => {"token" => "value"})).to eq("auth" => {"token" => "[FILTERED]"})
  end

  %w[country_code postcode error_code].each do |name|
    it "keeps #{name}" do
      expect(filter.filter(name => "value")).to eq(name => "value")
    end
  end
end
