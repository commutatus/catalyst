require "rails_helper"

RSpec.describe Catalyst::Configuration, "#content_security_policy_mode=" do
  subject(:config) { described_class.new }

  it "starts as report-only" do
    expect(config.content_security_policy_mode).to eq(:report_only)
  end

  it "rejects unknown modes" do
    expect { config.content_security_policy_mode = :strict }.to raise_error(ArgumentError, /content_security_policy_mode/)
  end
end
