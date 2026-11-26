require "rails_helper"

RSpec.describe Catalyst::Mcp::Instrumentation, type: :request do
  let(:user) { FactoryBot.create(:admin_user).tap { |u| u.cm_role.update!(is_catalyst_ai_enabled: true) } }
  let(:api_token) { Catalyst::ApiToken.create!(user:, name: "MCP instrumentation", token_type: :pat) }
  let(:headers) do
    {
      "Authorization" => "Bearer #{api_token.token}",
      "Content-Type" => "application/json",
      "Accept" => "application/json, text/event-stream"
    }
  end

  def mcp_request(method, params = {})
    post "/cm_admin/mcp", params: {jsonrpc: "2.0", id: 1, method:, params:}.to_json, headers:
  end

  it "routes MCP requests through Catalyst::McpController" do
    mcp_request("tools/list")

    expect(response).to have_http_status(:ok)
    expect(controller).to be_a(Catalyst::McpController)
    expect(response.parsed_body.dig("result", "tools")).to be_present
  end

  describe "Scout transaction name" do
    before { allow(ScoutApm::Transaction).to receive(:rename) }

    it 'is "MCP/tools/call <tool>" for a tool call' do
      mcp_request("tools/call", name: "list_models", arguments: {})

      expect(ScoutApm::Transaction).to have_received(:rename).with("MCP/tools/call list_models")
    end

    it 'is "MCP/<method>" for a request without a tool' do
      mcp_request("tools/list")

      expect(ScoutApm::Transaction).to have_received(:rename).with("MCP/tools/list")
    end

    it "still names a tool call that fails" do
      mcp_request("tools/call", name: "missing_tool", arguments: {})

      expect(ScoutApm::Transaction).to have_received(:rename).with("MCP/tools/call missing_tool")
    end
  end

  it "skips the rename when ScoutApm is not loaded" do
    hide_const("ScoutApm::Transaction")

    mcp_request("tools/list")

    expect(response).to have_http_status(:ok)
  end
end
