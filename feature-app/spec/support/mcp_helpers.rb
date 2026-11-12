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

RSpec.shared_context "with open MCP access" do
  include McpHelpers

  before do
    truncate_tables!("demo_forms")
    allow(CmAdmin::Authorization).to receive(:policy_scope) { |name, _action, relation = nil, **| (relation || name.constantize).all }
    allow(CmAdmin::Authorization).to receive(:authorize!)
  end
end
