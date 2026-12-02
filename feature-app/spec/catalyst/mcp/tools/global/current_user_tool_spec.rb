require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Global::CurrentUserTool do
  let(:tool) { described_class }
  let(:role) { Catalyst::Role.find_or_create_by(name: "MCP Current User Role") }
  let(:user) { FactoryBot.create(:user, ct_role: role, first_name: "Ada", last_name: "Lovelace") }

  before do
    Current.reset
    Catalyst::Current.reset
    Current.user = user
  end

  after do
    Current.reset
    Catalyst::Current.reset
  end

  def call_tool
    response = tool.call
    [response, JSON.parse(response.content.first[:text])]
  end

  describe "tool registration" do
    it "is registered as a global tool" do
      expect(Catalyst::Mcp::Server::GLOBAL_TOOLS).to include(described_class)
      expect(Catalyst::Mcp::Server.tools).to include(described_class)
    end

    it "is read-only and takes no arguments" do
      expect(tool.tool_name).to eq("current_user")
      expect(tool.input_schema_value.to_h[:properties]).to eq({})
      expect(tool.annotations_value.read_only_hint).to be(true)
    end
  end

  describe "#call" do
    it "returns Current.user serialized with the ct_show fields" do
      response, data = call_tool

      expect(response.error?).to be(false)
      expect(data["id"]).to eq(user.id)
      expect(data["first_name"]).to eq("Ada")
      expect(data["last_name"]).to eq("Lovelace")
      expect(data["email"]).to eq(user.email)
      expect(data["ct_role_name"]).to eq("MCP Current User Role")
      expect(data).to have_key("nested_fields")
    end
  end
end
