require "rails_helper"

RSpec.describe Catalyst::Mcp::Server do
  let(:project) { Rails.application.config.x.project_settings }

  describe ".server_instructions" do
    context "when mcp_system_prompt is set" do
      before { Catalyst.config.mcp_system_prompt = "Custom domain prompt for testing." }
      after { Catalyst.config.mcp_system_prompt = nil }

      it "returns the custom prompt" do
        expect(described_class.server_instructions(project)).to eq("Custom domain prompt for testing.")
      end
    end

    context "when mcp_system_prompt is blank" do
      after { Catalyst.config.mcp_system_prompt = nil }

      [nil, "", "  "].each do |blank|
        it "returns the fallback instruction for #{blank.inspect}" do
          Catalyst.config.mcp_system_prompt = blank

          expect(described_class.server_instructions(project))
            .to eq("Use these tools to work with #{project.name} records.")
        end
      end
    end
  end
end
