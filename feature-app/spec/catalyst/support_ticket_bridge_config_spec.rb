require "rails_helper"

RSpec.describe "Catalyst::SupportTicket admin configuration", type: :request do
  include Warden::Test::Helpers

  let(:bridge_only_actions) { %w[investigating waiting_for_info resolved done assignee_update tasks] }
  let(:bridge_only_filters) { %i[assignee_filter project_filter] }
  let(:bridge_only_columns) { %i[bridge_status assignee_names catalyst_installation_installation_name] }

  def ct_model = Catalyst::Model.find_by(name: "Catalyst::SupportTicket")

  def action_names = ct_model.available_actions.map(&:name)

  def filter_names = ct_model.available_actions.flat_map { |action| action.filters.to_a }.map(&:db_column_name)

  def index_column_names = ct_model.available_fields[:index].map(&:field_name)

  # The concern's included block holds the catalyst config; rerunning it rebuilds the registered model.
  def rebuild_ct_model
    Catalyst::SupportTicket.class_eval(&Catalyst::Admin::SupportTicket.instance_variable_get(:@_included_block))
    Catalyst.initialize_pending_model(Catalyst::SupportTicket)
  end

  context "when the app is not the Bridge platform" do
    it "does not register the Bridge-only actions, tab, filters or columns" do
      expect(action_names).not_to include(*bridge_only_actions)
      expect(filter_names).not_to include(*bridge_only_filters)
      expect(index_column_names).not_to include(*bridge_only_columns)
      expect(index_column_names).to include(:platform_status)
    end

    it "renders the index and show pages and has no tasks route" do
      ct_role = FactoryBot.create(:ct_role)
      ct_role.update_permissions("Catalyst::SupportTicket" => %w[index show].index_with { {"is_checked" => "1", "scope_name" => "all"} })
      ct_role.ct_permissions.reset
      login_as(FactoryBot.create(:user, ct_role:), scope: :user)
      ticket = Catalyst::SupportTicket.new(name: "Export fails", description: "The CSV export times out")
      ticket.save!(validate: false)

      get "/catalyst/ct_support_tickets"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Export fails")

      get "/catalyst/ct_support_tickets/#{ticket.id}"
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Tasks", "Platform Ticket")

      expect { get "/catalyst/ct_support_tickets/#{ticket.id}/tasks" }.to raise_error(ActionController::RoutingError)
    end
  end

  context "when the app is the Bridge platform" do
    before do
      allow(Catalyst).to receive(:bridge_platform?).and_return(true)
      rebuild_ct_model
    end

    after do
      RSpec::Mocks.space.proxy_for(Catalyst).reset
      rebuild_ct_model
    end

    it "registers the Bridge-only actions, tab, filters and columns" do
      expect(action_names).to include(*bridge_only_actions)
      expect(filter_names).to include(*bridge_only_filters)
      expect(index_column_names).to include(*bridge_only_columns)
      expect(index_column_names).not_to include(:platform_status)
    end
  end
end
