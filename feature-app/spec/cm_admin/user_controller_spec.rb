require 'rails_helper'

RSpec.describe CmAdmin::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:cm_role) { FactoryBot.create(:cm_role) }
  let(:user) { FactoryBot.create(:user, cm_role: cm_role) }

  before do
    sign_in user
  end

  describe 'GET #index' do
    let(:users) { FactoryBot.create_list(:user, 5, cm_role: cm_role) }

    it 'returns a OK status response' do
      get :index, params: { use_route: 'cm_admin/users' }
      expect(response).to have_http_status(:ok)
    end

    it 'renders users' do
      get :index, params: { use_route: 'cm_admin/users' }
      all_users = User.all
      expect(assigns(:ar_object).data).to match_array(all_users)
    end

    it 'filter users' do
      get :index, params: { use_route: 'cm_admin/users', filters: { search: user.email } }
      expect(assigns(:ar_object).data).to match_array([user])
    end
  end

  describe 'POST #create' do
    it 'returns a OK status response' do
      user_attributes = FactoryBot.attributes_for(:user, cm_role_id: CmRole.last.id)
      post :create, params: { use_route: 'cm_admin/users', user: user_attributes }
      expect(response).to have_http_status(:found)
    end

    it 'creates a new user' do
      user_attributes = FactoryBot.attributes_for(:user, cm_role_id: CmRole.last.id)
      post :create, params: { use_route: 'cm_admin/users', user: user_attributes }
      expect(User.last.email).to eq(user_attributes[:email])
    end
  end

  describe 'PATCH #update' do
    it 'returns a OK status response' do
      user_attributes = { first_name: 'Update Name' }
      patch :update, params: { use_route: 'cm_admin/users', id: user.id, user: user_attributes }
      expect(response).to have_http_status(:found)
    end

    it 'update given user' do
      user_attributes = { first_name: 'Update Name' }
      patch :update, params: { use_route: 'cm_admin/users', id: user.id, user: user_attributes }
      expect(User.find(user.id).first_name).to eq(user_attributes[:first_name])
    end
  end

  describe 'GET #show' do
    it 'returns a OK status response' do
      get :show, params: { use_route: 'cm_admin/users', id: user.id }
      expect(response).to have_http_status(:ok)
    end

    it 'renders given user' do
      get :show, params: { use_route: 'cm_admin/users', id: user.id }
      expect(assigns(:ar_object)).to eq(user)
    end
  end

  describe 'DELETE #destroy' do
    it 'returns a OK status response' do
      delete :destroy, params: { use_route: 'cm_admin/users', id: user.id }
      expect(response).to have_http_status(:found)
    end

    it 'deletes given user' do
      delete :destroy, params: { use_route: 'cm_admin/users', id: user.id }
      expect(User.exists?(user.id)).to be_falsey
    end
  end
end
