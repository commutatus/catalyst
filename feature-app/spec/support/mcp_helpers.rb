module McpHelpers
  def mcp_tool(model_name, action)
    cm_model = CmAdmin::Mcp::Registry.find_model!(model_name)
    CmAdmin::Mcp::Tools::Base.build_for(cm_model).find { |built| built.tool_name.end_with?("_#{action}") }
  end

  def call_mcp_tool(model_name, action, **args)
    JSON.parse(mcp_tool(model_name, action).call(**args).content.first[:text])
  end

  def json(value)
    JSON.parse(value.to_json)
  end
end

# Tools read through the signed-in user's policy; these specs test the tools, not the permissions
RSpec.shared_context "with open MCP access" do
  include McpHelpers

  before do
    # The suite database is seeded with demo forms; counts and sums assume a clean table.
    # TRUNCATE is transactional in Postgres, so the transactional fixture rolls it back.
    truncate_tables!("demo_forms")
    allow(CmAdmin::Mcp::Authorization).to receive(:policy_scope) { |model| model.all }
    allow(CmAdmin::Mcp::Authorization).to receive(:authorize!)
  end
end
