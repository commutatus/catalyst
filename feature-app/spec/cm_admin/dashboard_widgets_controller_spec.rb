require 'rails_helper'

RSpec.describe CmAdmin::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { { use_route: 'cm_admin/users' } }
  let!(:users) { FactoryBot.create_list(:admin_user, 3) }
  let(:user) { users.first }

  before do
    sign_in user
  end

  describe 'GET #dashboard_user' do
    before do
      get :dashboard_user, params: default_params
    end

    it 'returns an OK status response' do
      expect(response).to have_http_status(:ok)
    end

    it 'renders lazy widget frames with concrete widget ids' do
      expect(response.body).to include('loading="lazy"')
      widget_ids = response.body.scan(%r{/cm_admin/users/dashboard_user/widget/([a-z0-9_]+)}).flatten
      expect(widget_ids.size).to eq(4)
      expect(widget_ids.uniq.size).to eq(4)
      expect(widget_ids).to all(match(/^[a-z0-9_]+_[0-9a-f]{8}$/))
      frame_ids = response.body.scan(/id="dashboard_widget_([a-z0-9_]+)"/).flatten
      expect(frame_ids).to match_array(widget_ids)
    end
  end

  describe 'GET #cm_dashboard_widget' do
    it 'renders the widget partial for a valid widget id' do
      get :dashboard_user, params: default_params
      widget_id = response.body[%r{/cm_admin/users/dashboard_user/widget/([a-z0-9_]+)}, 1]
      get :cm_dashboard_widget, params: default_params.merge(widget_id:, dashboard_action_name: 'dashboard_user')
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("dashboard_widget_#{widget_id}")
    end

    it 'returns 404 for an unknown widget id' do
      get :cm_dashboard_widget, params: default_params.merge(widget_id: 'does_not_exist', dashboard_action_name: 'dashboard_user')
      expect(response).to have_http_status(:not_found)
    end
  end
end
