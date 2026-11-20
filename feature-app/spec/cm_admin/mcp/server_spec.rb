require "rails_helper"

RSpec.describe CmAdmin::Mcp::Server do
  let(:project) { Rails.application.config.x.project_settings }

  describe ".server_instructions" do
    context "when mcp_system_prompt is set" do
      before { CmAdmin.config.mcp_system_prompt = "Custom domain prompt for testing." }
      after { CmAdmin.config.mcp_system_prompt = nil }

      it "returns the custom prompt" do
        expect(described_class.server_instructions(project)).to eq("Custom domain prompt for testing.")
      end
    end

    context "when mcp_system_prompt is nil" do
      before { CmAdmin.config.mcp_system_prompt = nil }

      it "returns the fallback instruction with the project name" do
        expect(described_class.server_instructions(project))
          .to eq("Use these tools to read #{project.name} records (list, get and aggregate only).")
      end
    end

    context "when mcp_system_prompt is an empty string" do
      before { CmAdmin.config.mcp_system_prompt = "" }
      after { CmAdmin.config.mcp_system_prompt = nil }

      it "returns the fallback instruction with the project name" do
        expect(described_class.server_instructions(project))
          .to eq("Use these tools to read #{project.name} records (list, get and aggregate only).")
      end
    end
  end
end
