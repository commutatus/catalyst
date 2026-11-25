require "rails_helper"

RSpec.describe Catalyst::Api::CmSupportTickets::SyncComment do
  before do
    allow(Catalyst).to receive(:bridge_project_key).and_return("project-key")
    allow(Catalyst).to receive(:send_email)
    allow(Catalyst::SupportTicket).to receive(:make_request).and_return({"valid" => true})
  end

  let!(:ticket) do
    Catalyst::SupportTicket.create!(name: "Ticket", description: "Description", platform_ticket_id: "T-1")
  end

  def params_for(overrides = {})
    ActionController::Parameters.new({
      content: "Hello from bridge",
      created_by_name: "Bridge User",
      created_by_email: "bridge@example.com",
      project_key: "project-key",
      cm_support_ticket_id: ticket.id
    }.merge(overrides))
  end

  it "creates a comment on the support ticket" do
    result = described_class.call(params_for)

    expect(result[:success]).to be true
    expect(result[:http_status]).to eq(:ok)
    expect(result[:record]).to be_a(Catalyst::Comment)
    expect(result[:record].commentable).to eq(ticket)
    expect(result[:record].skip_bridge_sync).to be true
  end

  it "returns contract errors for invalid params" do
    result = described_class.call(ActionController::Parameters.new({}))

    expect(result[:success]).to be false
    expect(result[:http_status]).to eq(:unprocessable_entity)
    expect(result[:error]).to include("Invalid params")
    expect(result[:error]).to include("content:")
  end

  it "returns validation errors when the comment cannot be saved" do
    comment = Catalyst::Comment.new
    comment.errors.add(:base, "cannot be saved")
    allow(::Catalyst::Comments::Create).to receive(:call).and_return(comment)

    result = described_class.call(params_for)

    expect(result[:success]).to be false
    expect(result[:http_status]).to eq(:unprocessable_entity)
    expect(result[:error]).to include("cannot be saved")
  end
end
