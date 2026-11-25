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

      expect { post cm_admin_path(DemoForm, :create), params: { step: 7, demo_form: attributes } }.to change(DemoForm, :count).by(1)
      expect(response).to have_http_status(:found)
    end

    it "updates the record" do
      patch cm_admin_path(DemoForm, :update, demo_form), params: { step: 7, demo_form: { name: "Updated Name" } }

      expect(response).to have_http_status(:found)
      expect(demo_form.reload.name).to eq("Updated Name")
    end

    it "destroys the record" do
      expect { delete cm_admin_path(DemoForm, :destroy, demo_form) }.to change(DemoForm, :count).by(-1)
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
          demo_form: { name: "Updated Name" }
        )
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to destroy" do
        initial_count = DemoForm.count
        delete :destroy, params: default_params.merge(id: demo_form.id)

        raise "Expected destroy to be denied but record was deleted" if DemoForm.count < initial_count

        expect(response).to redirect_to("/cm_admin/access-denied")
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
          demo_form: { name: "Updated Name" }
        )
        expect(response).to redirect_to("/cm_admin/access-denied")
      end

      it "denies access to destroy" do
        initial_count = DemoForm.count
        delete :destroy, params: default_params.merge(id: demo_form.id)

        raise "Expected destroy to be denied but record was deleted" if DemoForm.count < initial_count

        expect(response).to redirect_to("/cm_admin/access-denied")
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
        expect do
          post :create, params: default_params.merge(
            step: 8,
            demo_form: FactoryBot.attributes_for(:demo_form, user_id: admin_user.id)
          )
        end.to change(DemoForm, :count).by(1)
        expect(response).to have_http_status(:found)
      end

      it "allows access to edit" do
        get :edit, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "allows access to update" do
        patch :update, params: default_params.merge(
          id: demo_form.id,
          step: 8,
          demo_form: { name: "Updated Name" }
        )
        expect(response).to have_http_status(:found)
        expect(demo_form.reload.name).to eq("Updated Name")
      end

      it "denies access to destroy" do
        initial_count = DemoForm.count
        delete :destroy, params: default_params.merge(id: demo_form.id)

        raise "Expected destroy to be denied but record was deleted" if DemoForm.count < initial_count

        expect(response).to redirect_to("/cm_admin/access-denied")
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
        expect do
          post :create, params: default_params.merge(
            step: 8,
            demo_form: FactoryBot.attributes_for(:demo_form, user_id: admin_user.id)
          )
        end.to change(DemoForm, :count).by(1)
        expect(response).to have_http_status(:found)
      end

      it "allows access to edit" do
        get :edit, params: default_params.merge(id: demo_form.id)
        expect(response).to have_http_status(:ok)
      end

      it "allows access to update" do
        patch :update, params: default_params.merge(
          id: demo_form.id,
          step: 8,
          demo_form: { name: "Admin Updated" }
        )
        expect(response).to have_http_status(:found)
        expect(demo_form.reload.name).to eq("Admin Updated")
      end

      it "allows access to destroy" do
        expect do
          delete :destroy, params: default_params.merge(id: demo_forms.last.id)
        end.to change(DemoForm, :count).by(-1)
      end
    end
  end

  describe "Permission Scope Tests" do
    before { DemoForm.delete_all }

    let!(:published_forms) { FactoryBot.create_list(:demo_form, 2, status: "published", user: admin_user) }
    let!(:draft_forms) { FactoryBot.create_list(:demo_form, 2, status: "draft", user: admin_user) }

    let!(:limited_role) { CmRole.find_or_create_by(name: "Test Limited") }
    let!(:limited_user) { FactoryBot.create(:user, cm_role: limited_role) }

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
