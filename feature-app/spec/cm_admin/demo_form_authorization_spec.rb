require "rails_helper"

RSpec.describe "DemoForm authorization", type: :request do
  context "when the role has no permissions" do
    it_behaves_like "cm_admin access", DemoForm, allowed: []
  end

  context "when the role is read-only" do
    it_behaves_like "cm_admin access", DemoForm, allowed: %i[index show]
  end

  context "when the role can edit but not destroy" do
    it_behaves_like "cm_admin access", DemoForm, allowed: %i[index show new edit]
  end

  context "when the role has every permission" do
    it_behaves_like "cm_admin access", DemoForm, allowed: :all
  end

  describe "what an allowed request does" do
    let(:owner) { FactoryBot.create(:user) }
    let!(:demo_form) { FactoryBot.create(:demo_form, user: owner) }

    before { cm_admin_sign_in(role: cm_admin_role(DemoForm => %i[index show new edit destroy])) }

    it "creates a record" do
      attributes = FactoryBot.attributes_for(:demo_form, user_id: owner.id)

      expect { post cm_admin_path(DemoForm, :create), params: {step: 7, demo_form: attributes} }.to change(DemoForm, :count).by(1)
      expect(response).to have_http_status(:found)
    end

    it "updates the record" do
      patch cm_admin_path(DemoForm, :update, demo_form), params: {step: 7, demo_form: {name: "Updated Name"}}

      expect(response).to have_http_status(:found)
      expect(demo_form.reload.name).to eq("Updated Name")
    end

    it "destroys the record" do
      expect { delete cm_admin_path(DemoForm, :destroy, demo_form) }.to change(DemoForm, :count).by(-1)
    end
  end

  describe "permission scope" do
    let(:owner) { FactoryBot.create(:user) }
    let!(:draft_form) { FactoryBot.create(:demo_form, status: "draft", user: owner) }
    let!(:published_forms) { FactoryBot.create_list(:demo_form, 2, status: "published", user: owner) }

    before do
      allow(DemoForm).to receive(:published).and_return(DemoForm.where(status: "published"))
      # DemoForm declares no policy_scopes, so cm_admin_role rightly refuses :published; the permission is written directly.
      role = cm_admin_role
      CmPermission.create!(cm_role: role, ar_model_name: "DemoForm", action_name: "index", scope_name: "published")
      cm_admin_sign_in(role:)
    end

    it "lists only the records in the permission scope" do
      index = cm_admin_index(DemoForm)

      expect(index).to include_records(published_forms)
      expect(index).not_to list_records(draft_form)
    end
  end
end
