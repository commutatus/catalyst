require 'rails_helper'

RSpec.describe CmAdmin::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { { use_route: 'cm_admin/users' } }
  let(:cm_role) { FactoryBot.create(:cm_role) }
  let!(:users) { FactoryBot.create_list(:user, 5, cm_role: cm_role) }
  let(:user) { users.first }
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
      it 'renders users' do
        all_users = User.all
        expect(assigns(:ar_object).data).to match_array(all_users)
      end
    end

    context 'when filter is present' do
      let(:request_params) { merge_params(filters: { search: user.email }) }
      it 'filter users' do
        expect(assigns(:ar_object).data).to match_array([user])
      end
    end
  end

  describe 'POST #create' do
    let(:user_attributes) { FactoryBot.attributes_for(:user, cm_role_id: CmRole.last.id) }
    let(:request_params) { merge_params(user: user_attributes) }

    before do
      post :create, params: request_params
    end

    it 'returns a OK status response' do
      expect(response).to have_http_status(:found)
    end

    it 'creates a new user' do
      expect(User.last.email).to eq(user_attributes[:email])
    end
  end

  describe 'PATCH #update' do
    let(:user_attributes) { { first_name: 'New Name' } }
    let(:request_params) { merge_params(id: user.id, user: user_attributes) }

    before do
      patch :update, params: request_params
    end

    it 'returns a OK status response' do
      expect(response).to have_http_status(:found)
    end

    it 'update given user' do
      expect(User.find(user.id).first_name).to eq(user_attributes[:first_name])
    end
  end

  describe 'GET #show' do
    let(:request_params) { merge_params(id: user.id) }

    before do
      get :show, params: request_params
    end

    it 'returns a OK status response' do
      expect(response).to have_http_status(:ok)
    end

    it 'renders given user' do
      expect(assigns(:ar_object)).to eq(user)
    end
  end

  describe 'DELETE #destroy' do
    let(:request_params) { merge_params(id: user.id) }

    before do
      delete :destroy, params: request_params
    end

    it 'returns a OK status response' do
      expect(response).to have_http_status(:found)
    end

    it 'deletes given user' do
      expect(User.exists?(user.id)).to be_falsey
    end
  end
end
