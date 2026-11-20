require "rails_helper"

RSpec.describe CmApi::CmSupportTickets::UpdateTicket do
  before do
    allow(CmAdmin).to receive(:bridge_project_key).and_return("project-key")
    allow(CmAdmin).to receive(:send_email)
    allow(CmSupportTicket).to receive(:make_request).and_return({"valid" => true})
  end

  let!(:ticket) do
    CmSupportTicket.create!(name: "Ticket", description: "Description", platform_ticket_id: "T-1")
  end

  it "updates the platform status without bridge sync" do
    result = described_class.call(id: ticket.id, platform_status: "in_progress")

    expect(result[:success]).to be true
    expect(result[:record]).to eq(ticket)
    expect(ticket.reload.platform_status).to eq("in_progress")
  end

  it "returns bad_request for a blank status" do
    result = described_class.call(id: ticket.id, platform_status: "")

    expect(result[:success]).to be false
    expect(result[:error]).to eq("Invalid params")
    expect(result[:http_status]).to eq(:bad_request)
  end

  it "returns not_found for a missing ticket" do
    result = described_class.call(id: 0, platform_status: "in_progress")

    expect(result[:success]).to be false
    expect(result[:error]).to eq("Not found")
    expect(result[:http_status]).to eq(:not_found)
  end

  it "prefers invalid params over not found" do
    result = described_class.call(id: 0, platform_status: "")

    expect(result[:error]).to eq("Invalid params")
    expect(result[:http_status]).to eq(:bad_request)
  end
end
