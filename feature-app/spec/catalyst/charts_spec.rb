require "rails_helper"

RSpec.describe Catalyst::Charts do
  describe ".js" do
    it "returns the @name sentinel the chart controller resolves to a registered formatter" do
      expect(described_class.js(:status_colors)).to eq("@status_colors")
      expect(described_class.js("fmt")).to eq("@fmt")
    end

    it "rejects names that are not JavaScript identifiers" do
      expect { described_class.js("not a name") }.to raise_error(ArgumentError, /identifier/)
      expect { described_class.js("2cool") }.to raise_error(ArgumentError, /identifier/)
    end
  end
end
