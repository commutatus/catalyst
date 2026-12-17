require "rails_helper"

RSpec.describe "Permission scope validation", type: :request do
  let(:manager_role) { catalyst_role(Catalyst::Role => %i[show create_role_permission], DemoForm => %i[index]) }
  let(:target_role) { FactoryBot.create(:ct_role) }

  def save_permission(model_name, action_name, scope_name)
    post "/catalyst/ct_roles/#{target_role.id}/create_role_permission",
      params: {role_permission: {model_name => {action_name => {is_checked: "1", scope_name:}}}}
  end

  def granted = target_role.ct_permissions.reload.map { |permission| [permission.ar_model_name, permission.action_name, permission.scope_name] }

  def store_scope(role, model_name, action_name, scope_name)
    role.ct_permissions.find_or_initialize_by(ar_model_name: model_name, action_name:).update!(scope_name:)
    role.touch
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

    it "saves a declared scope" do
      save_permission("Catalyst::FileImport", "index", "only_current_user")

      expect(granted).to eq([["Catalyst::FileImport", "index", "only_current_user"]])
    end
  end

  describe "using a stored scope" do
    let!(:demo_form) { FactoryBot.create(:demo_form) }

    it "shows no records and runs nothing when the stored scope is unknown" do
      store_scope(manager_role, "DemoForm", "index", "delete_all")
      catalyst_sign_in(role: manager_role)

      expect { get "/catalyst/demo_forms" }.not_to change(DemoForm, :count)
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("/catalyst/demo_forms/#{demo_form.id}")
    end
  end

  describe "helpers that apply the stored scope" do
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

    it "return no records and run nothing for an unknown scope" do
      store_scope(role, "DemoForm", "index", "delete_all")
      Catalyst::Authorization.load_permissions(user.reload)

      expect(permission_helper.ct_permission_scoped_records(DemoForm)).to eq([])
      expect(widget_helper.send(:apply_permission_scope, DemoForm)).to eq([])
      expect(DemoForm.count).to be_positive
    end
  end
end
