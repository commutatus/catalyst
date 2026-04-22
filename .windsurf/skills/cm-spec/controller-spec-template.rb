require 'rails_helper'

RSpec.describe CmAdmin::ModelNameController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { { use_route: 'cm_admin/model_names' } }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:model_names) { FactoryBot.create_list(:model_name, 5) }
  let(:model_name) { model_names.first }
  let(:request_params) { default_params }

  before do
    sign_in user
  end

  describe 'GET #index' do
    before do
      get :index, params: request_params
    end

    it 'returns a OK status response' do
      expect(response).to have_http_status(:ok)
    end

    context 'without filters' do
      it 'renders model_names' do
        all_model_names = ModelName.all
        expect(assigns(:ar_object).data).to match_array(all_model_names)
      end
    end
  end
end
