require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { {use_route: "cm_admin/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:constant) { FactoryBot.create(:constant) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Alpha Record", status: :draft, user:) }

  before do
    allow_any_instance_of(CmRole).to receive(:update_trackable_column)
    sign_in user
  end

  describe "GET #new" do
    it "renders display fields alongside form fields" do
      get :new, params: default_params

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("New Content Image")
      expect(response.body).to include("miro.medium.com/v2/1*SdXRP8f2Lhin89Tht_GRIA.jpeg")
      expect(response.body).to include("card-info")
      expect(response.body).to include('name="demo_form[name]"')
    end
  end

  describe "GET #edit" do
    it "renders display fields with the record's values" do
      get :edit, params: merge_params(id: demo_form.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Current Name")
      expect(response.body).to include("Current Status")
      expect(response.body).to include("Current Image")
      expect(response.body).to include("Record ID")
      expect(response.body).to include("Alpha Record")
      expect(response.body).to include("cm-badge-yellow")
      expect(response.body).to include("card-info")
    end

    it "keeps form fields editable alongside display fields" do
      get :edit, params: merge_params(id: demo_form.id)

      expect(response.body).to include('name="demo_form[name]"')
      expect(response.body).to include('name="demo_form[age]"')
    end

    it "renders display fields inside nested form fields" do
      constant_map = FactoryBot.create(:constant_map, mappable: demo_form, constant:)

      patch :update, params: merge_params(id: demo_form.id, target_step: 5, demo_form: {})

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-field-type="association"')
      expect(response.body).to include(constant_map.constant.name)
    end
  end
end
