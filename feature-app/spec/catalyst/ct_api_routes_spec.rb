require "rails_helper"

RSpec.describe "ct API routes", type: :request do
  before do
    allow(Catalyst).to receive(:bridge_project_key).and_return("project-key")
    allow(Catalyst).to receive(:send_email)
    allow(Catalyst::SupportTicket).to receive(:make_request).and_return({"valid" => true})
  end

  let!(:ticket) do
    Catalyst::SupportTicket.create!(name: "Ticket", description: "Description", platform_ticket_id: "T-1")
  end

  it "routes support ticket updates to the engine controller" do
    post "/cm_admin/ct_api/ct_support_tickets/999999/update_ticket", params: {platform_status: "in_progress"}

    expect(response).to have_http_status(:not_found)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body["errors"]).to eq("Not found")
  end

  it "renders an updated ticket through the Catalyst::Api blueprint" do
    post "/cm_admin/ct_api/ct_support_tickets/#{ticket.id}/update_ticket", params: {platform_status: "in_progress"}

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig("data", "id")).to eq(ticket.id)
    expect(response.parsed_body.dig("data", "name")).to eq("Ticket")
    expect(ticket.reload.platform_status).to eq("in_progress")
  end

  it "renders a synced comment through the Catalyst::Api blueprint" do
    post "/cm_admin/ct_api/ct_support_tickets/#{ticket.id}/sync_comment", params: {
      content: "Hello from bridge",
      created_by_name: "Bridge User",
      created_by_email: "bridge@example.com",
      project_key: "project-key",
      ct_support_ticket_id: ticket.id
    }

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig("data", "created_by_name")).to eq("Bridge User")
    expect(response.parsed_body.dig("data", "content")).to include("Hello from bridge")
    expect(ticket.comments.count).to eq(1)
  end
end
