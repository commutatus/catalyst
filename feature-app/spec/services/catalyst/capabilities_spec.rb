require "rails_helper"

RSpec.describe Catalyst::Capabilities::Registry do
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:capabilities) { described_class.for_model(ct_model) }
  let(:role) { Catalyst::Role.create!(name: "Workflow Role") }
  let(:user) { FactoryBot.create(:user, ct_role: role) }
  let!(:record) { FactoryBot.create(:demo_form, status: "draft", user:) }

  before do
    Current.reset
    Catalyst::Current.reset
    %w[index show create update approve bulk_approve].each do |action|
      Catalyst::Permission.create!(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: action, scope_name: "all")
    end
    %w[index show].each do |action|
      Catalyst::Permission.create!(ct_role_id: role.id, ar_model_name: "User", action_name: action, scope_name: "all")
    end
    Current.user = user
  end

  after do
    Current.reset
    Catalyst::Current.reset
  end

  def execute(operation, **args)
    capabilities.fetch(operation).call(args)
  end

  it "discovers standard operations and only explicitly compatible actions" do
    expect(capabilities.keys).to contain_exactly("list", "get", "aggregate", "create", "update", "approve", "bulk_approve")
  end

  it "does not expose models disabled for MCP" do
    allow(ct_model).to receive(:mcp_enabled?).and_return(false)
    expect(capabilities).to be_empty
  end

  it "respects the model's operation allowlist even for compatible actions" do
    allow(ct_model).to receive(:available_mcp_actions).and_return([:list])
    expect(capabilities.keys).to eq(["list"])
  end

  it "excludes write operations without form inputs" do
    allow(Catalyst::Mcp::FormInput).to receive(:for_new_action).with(ct_model).and_return(double(any_input?: false))
    allow(Catalyst::Mcp::FormInput).to receive(:for_edit_action).with(ct_model).and_return(double(any_input?: false))
    expect(capabilities.keys).not_to include("create", "update")
  end

  it "reads and aggregates records directly without an MCP response" do
    expect(execute("get", id: record.id)["id"]).to eq(record.id)
    expect(execute("list")[:data].map { |row| row["id"] }).to include(record.id)
    expect(execute("aggregate", function: "count", filters: {"user_id" => [user.id]})[:result]).to eq(1)
  end

  it "creates records using the declared form fields" do
    data = execute("create", name: "Workflow record", age: 30, user_id: user.id)
    expect(DemoForm.find(data["id"])).to have_attributes(name: "Workflow record", age: 30, status: "draft")
    expect(Catalyst::Current.action_type).to eq("default-via-workflow")
  end

  it "updates records using the declared form fields" do
    execute("update", id: record.id, name: "Updated", created_at: "2000-01-01")
    expect(record.reload.name).to eq("Updated")
    expect(record.created_at.year).not_to eq(2000)
  end

  it "runs registered custom actions with the workflow audit context" do
    expect(execute("approve", id: record.id)[:success]).to be(true)
    expect(record.reload.status).to eq("published")
    expect(Catalyst::Current.action_type).to eq("custom-via-workflow")
    expect(PaperTrail.request.whodunnit.to_s).to eq(user.id.to_s)
  end

  it "runs registered bulk actions without duplicate execution" do
    result = execute("bulk_approve", record_ids: [record.id, record.id])
    expect(result).to include(success: true, success_count: 1, failure_count: 0)
    expect(record.reload.status).to eq("published")
  end

  it "rejects invalid aggregate columns and bulk filters before executing" do
    expect { execute("aggregate", function: "sum", column: "name") }.to raise_error(ArgumentError)
    expect { execute("bulk_approve", filters: {"unknown" => "value"}) }.to raise_error(ArgumentError)
    expect(record.reload.status).to eq("draft")
  end

  it "checks permissions again when an existing capability is called" do
    service = capabilities.fetch("approve")
    service.call(id: record.id)
    record.reload.update!(status: "draft")
    role.ct_permissions.where(ar_model_name: "DemoForm", action_name: "approve").destroy_all
    expect { service.call(id: record.id) }.to raise_error(Pundit::NotAuthorizedError)
    expect(record.reload.status).to eq("draft")
  end

  it "keeps record scopes in force for direct service calls" do
    allow(Catalyst::Authorization).to receive(:policy_scope).with("DemoForm", :index, missing: :none).and_return(DemoForm.none)
    expect(execute("list")[:data]).to be_empty
    expect { execute("get", id: record.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "rejects custom actions outside the caller's scope" do
    allow(Catalyst::Authorization).to receive(:policy_scope).with("DemoForm", "approve", nil, missing: :none).and_return(DemoForm.none)
    expect { execute("approve", id: record.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(record.reload.status).to eq("draft")
  end

  it "fails closed without a current user" do
    Current.user = nil
    expect { execute("update", id: record.id, name: "Forbidden") }.to raise_error(ActiveRecord::RecordNotFound)
    expect(record.reload.name).not_to eq("Forbidden")
  end
end
