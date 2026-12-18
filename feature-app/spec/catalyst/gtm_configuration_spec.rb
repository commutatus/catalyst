require "rails_helper"

RSpec.describe Catalyst::Configuration do
  subject(:config) { described_class.new }

  describe "#gtm_enabled?" do
    it "needs both tracking and a container ID" do
      expect(config).not_to be_gtm_enabled

      config.enable_tracking = true
      expect(config).not_to be_gtm_enabled

      config.gtm_container_id = "GTM-ABC1234"
      expect(config).to be_gtm_enabled
    end
  end

  describe "#gtm_container_id=" do
    it "treats a blank ID as not set" do
      config.gtm_container_id = ""

      expect(config.gtm_container_id).to be_nil
    end

    it "rejects anything that isn't a container ID" do
      expect { config.gtm_container_id = "GTM-1');alert(1)//" }.to raise_error(ArgumentError, /gtm_container_id/)
    end
  end
end
