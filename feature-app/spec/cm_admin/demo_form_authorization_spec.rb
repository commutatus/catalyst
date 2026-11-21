require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "DemoForm authorization", :cm_admin, type: :request do
  let(:access_denied) { "/cm_admin/access-denied" }
  let(:owner) { FactoryBot.create(:user) }
  let!(:demo_forms) { FactoryBot.create_list(:demo_form, 3, user: owner) }
  let(:demo_form) { demo_forms.first }
  let(:new_attributes) { FactoryBot.attributes_for(:demo_form, user_id: owner.id) }

  def create_demo_form
    post cm_admin_path(DemoForm, :create), params: {step: 7, demo_form: new_attributes}
  end

  def update_demo_form(name)
    patch cm_admin_path(DemoForm, :update, demo_form), params: {step: 7, demo_form: {name:}}
  end

  def destroy_demo_form
    delete cm_admin_path(DemoForm, :destroy, demo_form)
  end

  shared_examples "denied" do |*actions|
    it "denies index", if: actions.include?(:index) do
      get cm_admin_path(DemoForm, :index)
      expect(response).to redirect_to(access_denied)
    end

    it "denies show", if: actions.include?(:show) do
      get cm_admin_path(DemoForm, :show, demo_form)
      expect(response).to redirect_to(access_denied)
    end

    it "denies new", if: actions.include?(:new) do
      get cm_admin_path(DemoForm, :new)
      expect(response).to redirect_to(access_denied)
    end

    it "denies create", if: actions.include?(:create) do
      expect { create_demo_form }.not_to change(DemoForm, :count)
      expect(response).to redirect_to(access_denied)
    end

    it "denies edit", if: actions.include?(:edit) do
      get cm_admin_path(DemoForm, :edit, demo_form)
      expect(response).to redirect_to(access_denied)
    end

    it "denies update", if: actions.include?(:update) do
      expect { update_demo_form("Updated Name") }.not_to change { demo_form.reload.name }
      expect(response).to redirect_to(access_denied)
    end

    it "denies destroy", if: actions.include?(:destroy) do
      expect { destroy_demo_form }.not_to change(DemoForm, :count)
      expect(response).to redirect_to(access_denied)
    end
  end

  shared_examples "allowed" do |*actions|
    it "allows index", if: actions.include?(:index) do
      get cm_admin_path(DemoForm, :index)
      expect(response).to have_http_status(:ok)
    end

    it "allows show", if: actions.include?(:show) do
      get cm_admin_path(DemoForm, :show, demo_form)
      expect(response).to have_http_status(:ok)
    end

    it "allows new", if: actions.include?(:new) do
      get cm_admin_path(DemoForm, :new)
      expect(response).to have_http_status(:ok)
    end

    it "allows create", if: actions.include?(:create) do
      expect { create_demo_form }.to change(DemoForm, :count).by(1)
      expect(response).to have_http_status(:found)
    end

    it "allows edit", if: actions.include?(:edit) do
      get cm_admin_path(DemoForm, :edit, demo_form)
      expect(response).to have_http_status(:ok)
    end

    it "allows update", if: actions.include?(:update) do
      update_demo_form("Updated Name")
      expect(response).to have_http_status(:found)
      expect(demo_form.reload.name).to eq("Updated Name")
    end

    it "allows destroy", if: actions.include?(:destroy) do
      expect { destroy_demo_form }.to change(DemoForm, :count).by(-1)
    end
  end

  context "when the role has no permissions" do
    before { cm_admin_sign_in(role: cm_admin_role) }

    it_behaves_like "denied", :index, :show, :new, :create, :edit, :update, :destroy
  end

  context "when the role is read-only" do
    before { cm_admin_sign_in(role: cm_admin_role(DemoForm => %i[index show])) }

    it_behaves_like "allowed", :index, :show
    it_behaves_like "denied", :new, :create, :edit, :update, :destroy
  end

  context "when the role can edit but not destroy" do
    before { cm_admin_sign_in(role: cm_admin_role(DemoForm => %i[index show new edit])) }

    it_behaves_like "allowed", :index, :show, :new, :create, :edit, :update
    it_behaves_like "denied", :destroy
  end

  context "when the role has every permission" do
    before { cm_admin_sign_in(role: cm_admin_role(DemoForm => %i[index show new edit destroy])) }

    it_behaves_like "allowed", :index, :show, :new, :create, :edit, :update, :destroy
  end

  describe "permission scope" do
    let!(:draft_form) { FactoryBot.create(:demo_form, status: "draft", user: owner) }
    let!(:published_forms) { FactoryBot.create_list(:demo_form, 2, status: "published", user: owner) }

    before do
      allow(DemoForm).to receive(:published).and_return(DemoForm.where(status: "published"))
      # DemoForm declares no policy_scopes, so cm_admin_role rightly refuses :published; the permission is written directly.
      role = cm_admin_role
      CmPermission.create!(cm_role: role, ar_model_name: "DemoForm", action_name: "index", scope_name: "published")
      cm_admin_sign_in(role:)
    end

    it "filters records based on permission scope" do
      get cm_admin_path(DemoForm, :index)

      records = assigns(:ar_object).data
      expect(records).to include(*published_forms)
      expect(records).not_to include(draft_form)
    end
  end
end
