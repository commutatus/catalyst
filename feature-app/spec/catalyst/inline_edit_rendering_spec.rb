require "rails_helper"

RSpec.describe Catalyst::JobController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { {use_route: "catalyst/jobs"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:job) { FactoryBot.create(:job, title: "Platform Engineer", status: :open) }

  before { sign_in user }

  describe "GET #index" do
    before { get :index, params: merge_params }

    it "renders an inline-edit input for the title column" do
      expect(response.body).to include('data-inline-edit-field-value="title"')
      expect(response.body).to include('data-inline-edit-type-value="input"')
      expect(response.body).to include('data-inline-edit-target="editor"')
    end

    it "renders an inline-edit dropdown for the status column" do
      expect(response.body).to include('data-inline-edit-field-value="status"')
      expect(response.body).to include('data-inline-edit-type-value="dropdown"')
    end

    it "points the editor at the record's update route" do
      expect(response.body).to include("data-inline-edit-url-value=\"/catalyst/jobs/#{job.id}\"")
      expect(response.body).to include("data-inline-edit-param-value=\"job\"")
    end

    it "does not render editors for columns without inline_edit" do
      expect(response.body).not_to include('data-inline-edit-field-value="questions_count"')
    end

    it "lists the status options as badges with the current one selected" do
      menu = Nokogiri::HTML5(response.body).at_css("tr#row-#{job.id} [data-inline-edit-field-value='status'] .menu")

      expect(menu.css("[role='option']").map { |option| option.text.squish }).to eq(%w[DRAFT OPEN CLOSED])
      expect(menu.at_css("[role='option'].selected")["data-value"]).to eq(job.status)
      expect(menu.at_css("[role='option'] .badge, [role='option'] [class*='ct-badge']")).to be_present
    end

    it "keeps a link to the record next to an editable first column" do
      cell = Nokogiri::HTML5(response.body).at_css("tr#row-#{job.id} td[data-column-name='title']")

      expect(cell.at_css(".inline-edit")).to be_present
      expect(cell.at_css("a.inline-edit__show-link")["href"]).to eq("/catalyst/jobs/#{job.id}")
    end

    it "tells the editor which view the field belongs to" do
      expect(response.body).to include('data-inline-edit-action-value="index"')
    end

    it "does not render a confirmation dialog" do
      expect(response.body).not_to include("inline-edit__confirm-modal")
    end
  end

  describe "repeated lookups" do
    let(:job_model) { Catalyst::Model.find_by(name: "Job") }

    before { FactoryBot.create_list(:job, 3) }

    it "walks the model's views once, not for every editable cell" do
      get :index, params: merge_params
      expect(job_model).not_to receive(:extract_fields)

      get :index, params: merge_params

      expect(response.body.scan('data-controller="inline-edit"').size).to be >= 8
    end
  end

  describe "a dropdown with no options" do
    let(:title_column) { Catalyst::Model.find_by(name: "Job").inline_editable_field("title", "index") }

    around do |example|
      original = title_column.inline_edit
      title_column.inline_edit = {type: :dropdown}
      example.run
    ensure
      title_column.inline_edit = original
    end

    it "renders the value as plain text" do
      get :index, params: merge_params

      expect(response.body).not_to include('data-inline-edit-field-value="title"')
      expect(response.body).to include("Platform Engineer")
    end
  end

  describe "escaping" do
    let!(:job) { FactoryBot.create(:job, title: "<img src=x onerror=alert(1)>", status: :open) }

    it "escapes the field value inside the editor display" do
      get :index, params: merge_params
      expect(response.body).not_to include("<img src=x onerror")
      expect(response.body).to include("&lt;img src=x")
    end
  end

  describe "GET #show" do
    before { get :show, params: merge_params(id: job.id) }

    it "renders inline-edit fields on the show page" do
      expect(response.body).to include('data-inline-edit-field-value="title"')
      expect(response.body).to include('data-inline-edit-field-value="status"')
      expect(response.body).to include("data-inline-edit-url-value=\"/catalyst/jobs/#{job.id}\"")
    end
  end

  describe "when the user can view but not update" do
    let(:ct_role) { FactoryBot.create(:ct_role) }
    let(:user) { FactoryBot.create(:user, ct_role:) }

    before do
      FactoryBot.create(:ct_permission, action_name: "index", ar_model_name: "Job", scope_name: "all", ct_role:)
    end

    it "renders the plain value instead of the editor" do
      get :index, params: merge_params
      expect(response.body).not_to include('data-controller="inline-edit"')
      expect(response.body).to include("Platform Engineer")
    end
  end
end

RSpec.describe Catalyst::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { {use_route: "catalyst/users"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:leave_balance) { FactoryBot.create(:employee_leave_balance, user:) }

  before { sign_in user }

  describe "GET #employee_leave_balances (associated table tab)" do
    it "renders an inline editor for a column declared on the parent model's tab" do
      get :employee_leave_balances, params: merge_params(id: user.id)

      expect(response.body).to include('data-inline-edit-field-value="total_credited"')
      expect(response.body).to include('data-inline-edit-model-value="User"')
      expect(response.body).to include('data-inline-edit-param-value="employee_leave_balance"')
      expect(response.body).to include("data-inline-edit-url-value=\"/catalyst/employee_leave_balances/#{leave_balance.id}\"")
    end

    it "shows a numeric value in the editor's display" do
      leave_balance.update!(total_credited: 20)

      get :employee_leave_balances, params: merge_params(id: user.id)

      value = Nokogiri::HTML5(response.body).at_css("[data-inline-edit-field-value='total_credited'] .inline-edit__value")
      expect(value.text).to eq("20.0")
    end
  end

  describe "when the role's edit permission is scoped to User Only" do
    let(:ct_role) { FactoryBot.create(:ct_role) }
    let(:user) { FactoryBot.create(:user, ct_role:) }
    let(:other_user) { FactoryBot.create(:user) }
    let!(:other_leave_balance) { FactoryBot.create(:employee_leave_balance, user: other_user, total_credited: 37) }

    before do
      FactoryBot.create(:ct_permission, action_name: "show", ar_model_name: "User", scope_name: "all", ct_role:)
      FactoryBot.create(:ct_permission, action_name: "employee_leave_balances", ar_model_name: "User",
        scope_name: "all", ct_role:)
      FactoryBot.create(:ct_permission, action_name: "edit", ar_model_name: "EmployeeLeaveBalance",
        scope_name: "user_only", ct_role:)
    end

    it "renders the inline editor on the current user's own rows" do
      get :employee_leave_balances, params: merge_params(id: user.id)

      expect(response.body).to include('data-inline-edit-field-value="total_credited"')
    end

    it "renders plain text on rows belonging to other users" do
      get :employee_leave_balances, params: merge_params(id: other_user.id)

      expect(response.body).to include("row-#{other_leave_balance.id}")
      expect(response.body).to include(other_leave_balance.total_credited.to_s)
      expect(response.body).not_to include('data-controller="inline-edit"')
    end
  end
end

RSpec.describe Catalyst::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { {use_route: "catalyst/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, api_token: "secret-token", user:) }

  before { sign_in user }

  describe "GET #show for a field flagged inline_edit that is not on the edit form" do
    it "renders the value as plain text without an editor" do
      get :show, params: merge_params(id: demo_form.id)

      expect(response.body).to include("secret-token")
      expect(response.body).not_to include('data-inline-edit-field-value="api_token"')
    end
  end
end
