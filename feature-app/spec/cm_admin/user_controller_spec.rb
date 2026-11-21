require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "User pages", :cm_admin, type: :request do
  let!(:users) { FactoryBot.create_list(:admin_user, 5) }
  let(:user) { users.first }

  before { cm_admin_sign_in(user) }

  describe "index" do
    it "lists the users" do
      index = cm_admin_index(User)

      expect(index.response).to have_http_status(:ok)
      expect(index).to include_records(users)
    end

    it "filters them by search" do
      expect(cm_admin_index(User, search: user.email)).to list_records(user)
    end
  end

  describe "create" do
    it "creates a user" do
      attributes = FactoryBot.attributes_for(:user, cm_role_id: CmRole.last.id).slice(:first_name, :last_name, :email, :cm_role_id)

      result = cm_admin_create(User, attributes)

      expect(result).to create_record(User).with(email: attributes[:email], first_name: attributes[:first_name])
      expect(result.response).to have_http_status(:found)
    end
  end

  describe "update" do
    it "updates the user" do
      expect(cm_admin_update(user, first_name: "New Name")).to succeed
      expect(user.reload.first_name).to eq("New Name")
    end
  end

  describe "show" do
    it "shows the user" do
      show = cm_admin_show(user)

      expect(show.response).to have_http_status(:ok)
      expect(show).to have_field(:email).with_value(user.email)
      expect(show).to have_tab(:user_tokens)
    end
  end

  describe "GET #index with a dashboard button" do
    let(:actions) { Nokogiri::HTML.fragment(response.body).at_css(".entity-header__actions") }

    before { get cm_admin_path(User, :index) }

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
    it "draws charts from the record's own methods" do
      get cm_admin_path(User, :show, user)

      chart = Nokogiri::HTML.fragment(response.body).at_css("[data-controller='chart'][data-chart-theme-value='cm_admin']")
      gauge = JSON.parse(chart["data-chart-option-value"])["series"].first
      expect(gauge).to include("type" => "gauge")
      expect(gauge["data"].first).to include("value" => 100)
      expect(response.body).to include("Leave usage", "No data available")
      expect(response.body).not_to include("Error rendering chart")
    end
  end

  describe "destroy" do
    let(:other_user) { users.last }

    it "deletes the user" do
      delete cm_admin_path(User, :destroy, other_user)

      expect(response).to have_http_status(:found)
      expect(User.exists?(other_user.id)).to be(false)
    end
  end
end
