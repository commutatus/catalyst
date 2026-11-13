require "rails_helper"

RSpec.describe CmAdmin::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "cm_admin/users"} }
  let!(:users) { FactoryBot.create_list(:admin_user, 5) }
  let(:user) { users.first }
  let(:request_params) { default_params }

  before do
    sign_in user
  end

  describe "GET #index" do
    before do
      get :index, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:ok)
    end

    context "without filters" do
      it "renders users" do
        all_users = User.all
        expect(assigns(:ar_object).data).to match_array(all_users)
      end
    end

    context "when filter is present" do
      let(:request_params) { merge_params(filters: {search: user.email}) }
      it "filter users" do
        expect(assigns(:ar_object).data).to match_array([user])
      end
    end
  end

  describe "POST #create" do
    let(:user_attributes) { FactoryBot.attributes_for(:user, cm_role_id: CmRole.last.id) }
    let(:request_params) { merge_params(user: user_attributes) }

    before do
      post :create, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:found)
    end

    it "creates a new user" do
      expect(User.last.email).to eq(user_attributes[:email])
    end
  end

  describe "PATCH #update" do
    let(:user_attributes) { {first_name: "New Name"} }
    let(:request_params) { merge_params(id: user.id, user: user_attributes) }

    before do
      patch :update, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:found)
    end

    it "update given user" do
      expect(User.find(user.id).first_name).to eq(user_attributes[:first_name])
    end
  end

  describe "GET #show" do
    let(:request_params) { merge_params(id: user.id) }

    before do
      get :show, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:ok)
    end

    it "renders given user" do
      expect(assigns(:ar_object)).to eq(user)
    end
  end

  describe "GET #index with a dashboard button" do
    render_views

    let(:actions) { Nokogiri::HTML.fragment(response.body).at_css(".entity-header__actions") }

    before { get :index, params: request_params }

    it "links to a dashboard declared with show_on_index: true" do
      link = actions.at_css(".custom-action-list a[href$='/users/dashboard_user']")

      expect(link.text.strip).to eq("User Dashboard")
      expect(link["class"]).to include("btn-secondary")
      expect(link.at_css("i")["class"]).to eq("fa-solid fa-chart-line")
    end

    it "also adds it to the actions menu used on small screens" do
      expect(actions.at_css("#mobileActionsDropdown + ul.menu a[href$='/users/dashboard_user']")).to be_present
    end

    it "leaves out dashboards declared without it" do
      expect(actions.at_css("a[href$='/users/dashboard_admin']")).to be_nil
    end
  end

  describe "GET #index with an aligned dashboard button" do
    render_views

    let(:dashboard) { CmAdmin::Model.find_by(name: "User").available_actions.find { |action| action.name == "dashboard_user" } }
    let(:page) { Nokogiri::HTML.fragment(response.body) }
    let(:link) { "a[href$='/users/dashboard_user']" }

    around do |example|
      original = dashboard.show_on_index
      example.run
    ensure
      dashboard.show_on_index = original
    end

    def places
      {
        left: page.css(".entity-header__info .entity-header__shortcuts #{link}").size,
        center: page.css(".entity-header > .entity-header__center #{link}").size,
        right: page.css(".entity-header__actions .custom-action-list #{link}").size
      }
    end

    {left: {left: 1}, center: {center: 1}, right: {right: 1}}.each do |alignment, expected|
      it "puts the button only at the #{alignment} when show_on_index is :#{alignment}" do
        dashboard.show_on_index = alignment
        get :index, params: request_params

        expect(places).to eq({left: 0, center: 0, right: 0}.merge(expected))
        expect(page.css("#mobileActionsDropdown + ul.menu #{link}").size).to eq(1)
      end
    end

    it "puts it at the right when show_on_index is true" do
      dashboard.show_on_index = true
      get :index, params: request_params

      expect(places).to eq(left: 0, center: 0, right: 1)
    end

    it "marks the bar so the title and actions share the space around a centred button" do
      dashboard.show_on_index = :center
      get :index, params: request_params

      expect(page.at_css(".entity-header.entity-header--has-center")).to be_present
    end

    it "leaves the bar unmarked without a centred button" do
      dashboard.show_on_index = :left
      get :index, params: request_params

      expect(page.at_css(".entity-header--has-center")).to be_nil
    end

    it "rejects an alignment that does not exist" do
      cm_model = CmAdmin::Model.find_by(name: "User")

      expect { cm_model.cm_dashboard(:dashboard_user, show_on_index: :middle) {} }
        .to raise_error(ArgumentError, /show_on_index must be true, false or one of :left, :center, :right, got :middle/)
    end
  end

  describe "cm_dashboard show_on_index" do
    let(:cm_model) { CmAdmin::Model.find_by(name: "User") }
    let(:dashboards) { cm_model.available_actions.select { |action| action.action_type == :dashboard } }

    it "is off unless asked for" do
      expect(dashboards.to_h { |action| [action.name, action.show_on_index] })
        .to eq("dashboard_user" => true, "dashboard_admin" => false)
    end
  end

  describe "GET #show with charts" do
    render_views

    it "draws charts from the record's own methods" do
      get :show, params: merge_params(id: user.id)

      chart = Nokogiri::HTML.fragment(response.body).at_css("[data-controller='chart'][data-chart-theme-value='vintage']")
      gauge = JSON.parse(chart["data-chart-option-value"])["series"].first
      expect(gauge).to include("type" => "gauge")
      expect(gauge["data"].first).to include("value" => 100)
      expect(response.body).to include("Leave usage", "No data available")
      expect(response.body).not_to include("Error rendering chart")
    end
  end

  describe "DELETE #destroy" do
    let(:request_params) { merge_params(id: user.id) }

    before do
      delete :destroy, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:found)
    end

    it "deletes given user" do
      expect(User.exists?(user.id)).to be_falsey
    end
  end
end
