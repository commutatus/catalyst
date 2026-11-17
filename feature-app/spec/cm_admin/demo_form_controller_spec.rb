require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "cm_admin/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_forms) do
    %w[Alpha Bravo Charlie Delta Echo].map { |prefix| FactoryBot.create(:demo_form, name: "#{prefix} Record") }
  end
  let(:demo_form) { demo_forms.first }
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
      it "renders demo_forms" do
        all_demo_forms = DemoForm.all
        expect(assigns(:ar_object).data).to match_array(all_demo_forms)
      end
    end

    context "when filter is present" do
      let(:request_params) { merge_params(filters: {search: demo_form.name}) }
      it "filter demo_forms" do
        expect(assigns(:ar_object).data).to match_array([demo_form])
      end
    end

    context "query counts", :render_views do
      render_views

      it "issues at most one cm_permissions query and no per-row scope checks" do
        queries = count_queries { get :index, params: default_params }

        permission_queries = queries.count { |payload| payload[:sql] =~ /cm_permissions/i }
        row_scope_queries = queries.count do |payload|
          payload[:sql] =~ /SELECT 1 AS one.*"demo_forms"\."id" =/i
        end

        expect(permission_queries).to be <= 1
        expect(row_scope_queries).to eq(0)
      end
    end
  end

  describe "POST #create" do
    let(:demo_form_attributes) { FactoryBot.attributes_for(:demo_form, user_id: user.id) }
    let(:request_params) { merge_params(step: 7, demo_form: demo_form_attributes) }

    before do
      post :create, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:found)
    end

    it "creates a new demo_form" do
      expect(DemoForm.last.name).to eq(demo_form_attributes[:name])
    end
  end

  describe "PATCH #update" do
    let(:demo_form_attributes) { {name: "New Name"} }
    let(:request_params) { merge_params(id: demo_form.id, step: 7, demo_form: demo_form_attributes) }

    before do
      patch :update, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:found)
    end

    it "update given demo_form" do
      expect(DemoForm.find(demo_form.id).name).to eq(demo_form_attributes[:name])
    end
  end

  describe "GET #show" do
    let(:request_params) { merge_params(id: demo_form.id) }

    before do
      get :show, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:ok)
    end

    it "renders given demo_form" do
      expect(assigns(:ar_object)).to eq(demo_form)
    end
  end

  describe "DELETE #destroy" do
    let(:request_params) { merge_params(id: demo_form.id) }

    before do
      delete :destroy, params: request_params
    end

    it "returns a OK status response" do
      expect(response).to have_http_status(:found)
    end

    it "deletes given demo_form" do
      expect(DemoForm.exists?(demo_form.id)).to be_falsey
    end
  end
end
