require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "cm_admin/demo_forms"} }

  let!(:admin_role) { CmRole.find_or_create_by(name: "Test Admin") }
  let!(:viewer_role) { CmRole.find_or_create_by(name: "Test Viewer") }
  let!(:editor_role) { CmRole.find_or_create_by(name: "Test Editor") }
  let!(:empty_role) { CmRole.find_or_create_by(name: "Test Empty") }

  let!(:admin_user) { FactoryBot.create(:user, cm_role: admin_role) }
  let!(:viewer_user) { FactoryBot.create(:user, cm_role: viewer_role) }
  let!(:editor_user) { FactoryBot.create(:user, cm_role: editor_role) }
  let!(:no_role_user) { FactoryBot.create(:user, cm_role: empty_role) }

  let!(:demo_forms) { FactoryBot.create_list(:demo_form, 3, user: admin_user) }
  let(:demo_form) { demo_forms.first }

  before do
    CmPermission.where(cm_role_id: [admin_role.id, viewer_role.id, editor_role.id, empty_role.id]).destroy_all

    %w[index show new create edit update destroy].each do |action|
      CmPermission.find_or_create_by(
        cm_role_id: admin_role.id,
        ar_model_name: "DemoForm",
        action_name: action
      ) do |permission|
        permission.scope_name = "all"
      end
    end

    %w[index show].each do |action|
      CmPermission.find_or_create_by(
        cm_role_id: viewer_role.id,
        ar_model_name: "DemoForm",
        action_name: action
      ) do |permission|
        permission.scope_name = "all"
      end
    end

    %w[index show new create edit update].each do |action|
      CmPermission.find_or_create_by(
        cm_role_id: editor_role.id,
        ar_model_name: "DemoForm",
        action_name: action
      ) do |permission|
        permission.scope_name = "all"
      end
    end
  end

  describe "Authorization Tests" do
    context "when user has role with no permissions" do
      before { sign_in no_role_user }

      it "denies access to index" do
        get :index, params: default_params
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to show" do
        get :show, params: default_params.merge(id: demo_form.id)
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to new" do
        get :new, params: default_params
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to create" do
        post :create, params: default_params.merge(
          demo_form: FactoryBot.attributes_for(:demo_form, user_id: admin_user.id)
        )
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to edit" do
        get :edit, params: default_params.merge(id: demo_form.id)
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to update" do
        patch :update, params: default_params.merge(
          id: demo_form.id,
          demo_form: {name: "Updated Name"}
        )
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to destroy" do
        initial_count = DemoForm.count
        delete :destroy, params: default_params.merge(id: demo_form.id)

        if DemoForm.count < initial_count
          fail "Expected destroy to be denied but record was deleted"
        else
          expect(response).to redirect_to("/cm_admin/access-denied")
        end
      end
    end

    context "when user has viewer role (read-only)" do
      before { sign_in viewer_user }

      it "allows access to index" do
        get :index, params: default_params
        expect(response).to have_http_status(:ok)
      end

      it "allows access to show" do
        get :show, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "denies access to new" do
        get :new, params: default_params
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to create" do
        post :create, params: default_params.merge(
          demo_form: FactoryBot.attributes_for(:demo_form, user_id: admin_user.id)
        )
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to edit" do
        get :edit, params: default_params.merge(id: demo_form.id)
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to update" do
        patch :update, params: default_params.merge(
          id: demo_form.id,
          demo_form: {name: "Updated Name"}
        )
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to destroy" do
        initial_count = DemoForm.count
        delete :destroy, params: default_params.merge(id: demo_form.id)

        if DemoForm.count < initial_count
          fail "Expected destroy to be denied but record was deleted"
        else
          expect(response).to redirect_to("/cm_admin/access-denied")
        end
      end
    end

    context "when user has editor role (no destroy)" do
      before { sign_in editor_user }

      it "allows access to index" do
        get :index, params: default_params
        expect(response).to have_http_status(:ok)
      end

      it "allows access to show" do
        get :show, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "allows access to new" do
        get :new, params: default_params
        expect(response).to have_http_status(:ok)
      end

      it "allows access to create" do
        expect {
          post :create, params: default_params.merge(
            demo_form: FactoryBot.attributes_for(:demo_form, user_id: admin_user.id)
          )
        }.to change(DemoForm, :count).by(1)
        expect(response).to have_http_status(:found)
      end

      it "allows access to edit" do
        get :edit, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "allows access to update" do
        patch :update, params: default_params.merge(
          id: demo_form.id,
          demo_form: {name: "Updated Name"}
        )
        expect(response).to have_http_status(:found)
        expect(demo_form.reload.name).to eq("Updated Name")
      end

      it "denies access to destroy" do
        initial_count = DemoForm.count
        delete :destroy, params: default_params.merge(id: demo_form.id)

        if DemoForm.count < initial_count
          fail "Expected destroy to be denied but record was deleted"
        else
          expect(response).to redirect_to("/cm_admin/access-denied")
        end
      end
    end

    context "when user has admin role (full access)" do
      before { sign_in admin_user }

      it "allows access to index" do
        get :index, params: default_params
        expect(response).to have_http_status(:ok)
      end

      it "allows access to show" do
        get :show, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "allows access to new" do
        get :new, params: default_params
        expect(response).to have_http_status(:ok)
      end

      it "allows access to create" do
        expect {
          post :create, params: default_params.merge(
            demo_form: FactoryBot.attributes_for(:demo_form, user_id: admin_user.id)
          )
        }.to change(DemoForm, :count).by(1)
        expect(response).to have_http_status(:found)
      end

      it "allows access to edit" do
        get :edit, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "allows access to update" do
        patch :update, params: default_params.merge(
          id: demo_form.id,
          demo_form: {name: "Admin Updated"}
        )
        expect(response).to have_http_status(:found)
        expect(demo_form.reload.name).to eq("Admin Updated")
      end

      it "allows access to destroy" do
        expect {
          delete :destroy, params: default_params.merge(id: demo_forms.last.id)
        }.to change(DemoForm, :count).by(-1)
      end
    end
  end

  describe "Permission Lookup Performance" do
    before { sign_in admin_user }

    it "loads the role permissions once instead of per table cell" do
      permission_queries = []
      subscriber = lambda do |_name, _start, _finish, _id, payload|
        permission_queries << payload[:sql] if payload[:sql].include?("FROM \"cm_permissions\"")
      end

      ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
        get :index, params: default_params
      end

      expect(response).to have_http_status(:ok)
      expect(permission_queries.size).to be <= 1
    end
  end

  describe "Permission Scope Tests" do
    let!(:published_forms) { FactoryBot.create_list(:demo_form, 2, status: "published", user: admin_user) }
    let!(:draft_forms) { FactoryBot.create_list(:demo_form, 2, status: "draft", user: admin_user) }

    let!(:limited_role) { CmRole.find_or_create_by(name: "Test Limited") }
    let!(:limited_user) { FactoryBot.create(:user, cm_role: limited_role) }

    before do
      allow(DemoForm).to receive(:published).and_return(
        DemoForm.where(status: "published")
      )

      @demo_form_model = CmAdmin::Model.find_by(name: "DemoForm")
      @original_policy_scopes = @demo_form_model.policy_scopes
      @demo_form_model.policy_scopes([{display_name: "Published", scope_name: "published"}])

      CmPermission.find_or_create_by(
        cm_role_id: limited_role.id,
        ar_model_name: "DemoForm",
        action_name: "index",
        scope_name: "published"
      )

      sign_in limited_user
    end

    after do
      @demo_form_model.policy_scopes(@original_policy_scopes)
    end

    it "filters records based on permission scope" do
      get :index, params: default_params

      assigned_records = assigns(:ar_object).data
      expect(assigned_records).to match_array(published_forms)
      expect(assigned_records).not_to include(*draft_forms)
    end
  end
end
