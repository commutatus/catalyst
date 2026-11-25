require "rails_helper"

RSpec.describe "DemoForm pages", type: :request do
  let!(:user) { cm_admin_sign_in }
  let!(:demo_forms) do
    %w[Alpha Bravo Charlie Delta Echo].map { |prefix| FactoryBot.create(:demo_form, name: "#{prefix} Record") }
  end
  let(:demo_form) { demo_forms.first }

  describe "index" do
    it "lists the demo forms" do
      index = cm_admin_index(DemoForm)

      expect(index.response).to have_http_status(:ok)
      expect(index).to include_records(demo_forms)
    end

    it "filters them by search" do
      expect(cm_admin_index(DemoForm, search: demo_form.name)).to list_records(demo_form)
    end
  end

  describe "POST #create" do
    let(:demo_form_attributes) { FactoryBot.attributes_for(:demo_form, user_id: user.id) }
    let(:request_params) { merge_params(step: 8, demo_form: demo_form_attributes) }

      result = cm_admin_create(DemoForm, attributes)

      expect(result).to create_record(DemoForm).with(name: attributes[:name], age: attributes[:age], user:)
      expect(result.response).to redirect_to(cm_admin_path(DemoForm, :show, result.record))
    end
  end

  describe "update" do
    it "updates the demo form" do
      result = cm_admin_update(demo_form, name: "New Name")

      expect(result).to succeed
      expect(result.response).to have_http_status(:found)
      expect(demo_form.reload.name).to eq("New Name")
    end
  end

  describe "show" do
    it "shows the demo form" do
      show = cm_admin_show(demo_form)

      expect(show.response).to have_http_status(:ok)
      expect(show).to have_field(:name).with_value(demo_form.name)
    end
  end

  describe "destroy" do
    it "deletes the demo form" do
      delete cm_admin_path(DemoForm, :destroy, demo_form)

      expect(response).to have_http_status(:found)
    end

    it "creates a new demo_form" do
      expect(DemoForm.last.name).to eq(demo_form_attributes[:name])
    end
  end

  describe "PATCH #update" do
    let(:demo_form_attributes) { {name: "New Name"} }
    let(:request_params) { merge_params(id: demo_form.id, step: 8, demo_form: demo_form_attributes) }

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
