require "rails_helper"

RSpec.describe "Permission scope validation", type: :request do
  let(:manager_role) { catalyst_role(Catalyst::Role => %i[show create_role_permission], DemoForm => %i[index]) }
  let(:target_role) { FactoryBot.create(:ct_role) }

  def save_permission(model_name, action_name, scope_name)
    catalyst_request :post, "/catalyst/ct_roles/#{target_role.id}/create_role_permission",
      params: {role_permission: {model_name => {action_name => {is_checked: "1", scope_name:}}}}
  end

  def granted = target_role.ct_permissions.reload.map { |permission| [permission.ar_model_name, permission.action_name, permission.scope_name] }

  def store_scope(role, model_name, action_name, scope_name)
    role.ct_permissions.find_or_initialize_by(ar_model_name: model_name, action_name:).update!(scope_name:)
    role.touch
  end

  it "shows the permissions page in an app without a Constant model" do
    hide_const("Constant")
    catalyst_sign_in(role: catalyst_role(Catalyst::Role => %i[show permissions]))
    catalyst_request :get, "/catalyst/ct_roles/#{target_role.id}/permissions"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("role_permission[Catalyst::Role][rich_text_templates]")
  end

  describe "saving from the role page" do
    before { catalyst_sign_in(role: manager_role) }

    it "rejects a method name that is not a declared scope" do
      save_permission("DemoForm", "index", "delete_all")

      expect(granted).to be_empty
      expect(flash.to_h.to_s).to include("delete_all is not a scope of DemoForm#index")
    end

    it "saves nothing when one of the permissions is rejected" do
      post "/catalyst/ct_roles/#{target_role.id}/create_role_permission", params: {role_permission: {
        "User" => {"index" => {is_checked: "1", scope_name: "all"}},
        "DemoForm" => {"index" => {is_checked: "1", scope_name: "delete_all"}}
      }}

      expect(granted).to be_empty
    end

    it "rejects a scope for an unknown model or action" do
      save_permission("Kernel", "index", "exit")
      save_permission("DemoForm", "unknown_action", "delete_all")

      expect(granted).to be_empty
    end

    it "rejects full access to an unknown model or action" do
      save_permission("Kernel", "index", "all")
      save_permission("DemoForm", "unknown_action", "all")

      expect(granted).to be_empty
    end

    it "saves the email notifications permission with full access only" do
      save_permission("Catalyst::EmailLog", "receive_email_notifications", "delete_all")
      expect(granted).to be_empty

      save_permission("Catalyst::EmailLog", "receive_email_notifications", "all")
      expect(granted).to eq([["Catalyst::EmailLog", "receive_email_notifications", "all"]])
    end

    it "saves the create companion of a model that only declares new" do
      model = Catalyst::Model.find_by(name: "DemoForm")
      allow(model).to receive(:find_action).and_call_original
      allow(model).to receive(:find_action).with("create").and_return(nil)

      save_permission("DemoForm", "new", "published")

      expect(granted).to contain_exactly(%w[DemoForm new published], %w[DemoForm create published])
    end

    it "saves a declared scope" do
      save_permission("Catalyst::FileImport", "index", "only_current_user")

      expect(granted).to eq([["Catalyst::FileImport", "index", "only_current_user"]])
    end
  end

  describe "using a stored scope" do
    let!(:demo_form) { FactoryBot.create(:demo_form) }

    it "shows no records and runs nothing when the stored scope is unknown", catalyst_errors: :allow do
      store_scope(manager_role, "DemoForm", "index", "delete_all")
      catalyst_sign_in(role: manager_role)

      expect { get "/catalyst/demo_forms" }.not_to change(DemoForm, :count)
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("/catalyst/demo_forms/#{demo_form.id}")
    end
  end

  describe "caching the scope check" do
    let!(:demo_form) { FactoryBot.create(:demo_form, :published) }

    it "doesn't carry the result over to the next request", catalyst_errors: :allow do
      store_scope(manager_role, "DemoForm", "index", "published")
      catalyst_sign_in(role: manager_role)
      record_path = "/catalyst/demo_forms/#{demo_form.id}"

      get "/catalyst/demo_forms"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(record_path)

      allow(Catalyst::Model.find_by(name: "DemoForm")).to receive(:permission_scope_options).and_return([["Full Access", "all"]])
      get "/catalyst/demo_forms"
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(record_path)
    end
  end

  describe "helpers that apply the stored scope", catalyst_errors: :allow do
    let(:role) { catalyst_role(DemoForm => %i[index]) }
    let(:user) { FactoryBot.create(:user, ct_role: role) }
    let(:permission_helper) { Object.new.extend(Catalyst::PermissionHelper) }
    let(:widget_helper) do
      action = Catalyst::Model.find_by(name: "DemoForm").find_action("index")
      Object.new.extend(Catalyst::PermissionHelper, Catalyst::ViewHelpers::WidgetHelper)
        .tap { |helper| helper.instance_variable_set(:@current_action, action) }
    end

    before do
      FactoryBot.create(:demo_form)
      Current.user = user
    end

    it "return every record for the full access scope" do
      Catalyst::Authorization.load_permissions(user)

      expect(permission_helper.ct_permission_scoped_records(DemoForm)).to match_array(DemoForm.all)
      expect(widget_helper.send(:apply_permission_scope, DemoForm)).to match_array(DemoForm.all)
    end

    it "look a scope up once per request" do
      store_scope(role, "DemoForm", "index", "published")
      Catalyst::Authorization.load_permissions(user.reload)
      model = Catalyst::Model.find_by(name: "DemoForm")
      allow(model).to receive(:permission_scope_options).and_call_original

      3.times { permission_helper.ct_permission_scoped_records(DemoForm) }
      expect(model).to have_received(:permission_scope_options).once

      Catalyst::Current.reset
      Catalyst::Authorization.load_permissions(user)
      permission_helper.ct_permission_scoped_records(DemoForm)
      expect(model).to have_received(:permission_scope_options).twice
    end

    it "log and report an unknown scope once per request" do
      store_scope(role, "DemoForm", "index", "delete_all")
      Catalyst::Authorization.load_permissions(user.reload)
      allow(Rails.logger).to receive(:warn)

      reports = capture_error_reports { 3.times { permission_helper.ct_permission_scoped_records(DemoForm) } }

      expect(reports.map { |report| [report.error.class, report.context[:role_id]] })
        .to eq([[Catalyst::Authorization::UndeclaredScopeError, role.id]])
      expect(Rails.logger).to have_received(:warn).with(/delete_all is not a declared scope of DemoForm#index/).once
    end

    it "return no records and run nothing for an unknown scope" do
      store_scope(role, "DemoForm", "index", "delete_all")
      Catalyst::Authorization.load_permissions(user.reload)

      expect(permission_helper.ct_permission_scoped_records(DemoForm)).to eq([])
      expect(widget_helper.send(:apply_permission_scope, DemoForm)).to eq([])
      expect(DemoForm.count).to be_positive
    end
  end
end
