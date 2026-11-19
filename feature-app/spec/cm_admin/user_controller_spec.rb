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

  describe "GET #user_tokens (tab page)" do
    render_views

    let(:actions) { Nokogiri::HTML.fragment(response.body).at_css(".entity-header__actions") }

    before { get :user_tokens, params: merge_params(id: user.id) }

    it "returns a OK status response" do
      expect(response).to have_http_status(:ok)
    end

    it "renders the member actions, like on the profile tab" do
      expect(actions.at_css(".custom-action-list")).to be_present
      expect(actions.at_css("a[href$='/users/#{user.id}/edit']")).to be_present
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

  describe "cm_dashboard show_on_index" do
    let(:cm_model) { CmAdmin::Model.find_by(name: "User") }
    let(:dashboards) { cm_model.available_actions.select { |action| action.action_type == :dashboard } }

    it "is off unless asked for" do
      expect(dashboards.to_h { |action| [action.name, action.show_on_index] })
        .to eq("dashboard_user" => true, "dashboard_admin" => false)
    end

    it "rejects a value that is not a boolean" do
      expect { cm_model.cm_dashboard(:dashboard_user, show_on_index: :middle) {} }
        .to raise_error(ArgumentError, "show_on_index must be true or false, got :middle")
    end
  end

  describe "GET #show with charts" do
    render_views

    it "draws charts from the record's own methods" do
      get :show, params: merge_params(id: user.id)

      chart = Nokogiri::HTML.fragment(response.body).at_css("[data-controller='chart'][data-chart-theme-value='cm_admin']")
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
