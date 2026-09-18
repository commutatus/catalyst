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

    it 'renders lazy widget frames with concrete widget indexes' do
      expect(response.body).to include('loading="lazy"')
      expect(response.body).to include('/cm_admin/users/dashboard_user/widget/0')
      expect(response.body).to include('/cm_admin/users/dashboard_user/widget/1')
      expect(response.body).to include('dashboard_widget_chart_data_0')
      expect(response.body).to include('dashboard_widget_summary_data_1')
      expect(response.body).to include('dashboard_widget_recent_activity_2')
      expect(response.body).to include('dashboard_widget_recent_activity_3')
    end
  end

  describe 'GET #cm_dashboard_widget' do
    it 'renders the widget partial for a valid index' do
      get :cm_dashboard_widget, params: default_params.merge(widget_index: 0, dashboard_action_name: 'dashboard_user')
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('dashboard_widget_chart_data_0')
    end

    it 'returns 404 for an out-of-range index' do
      get :cm_dashboard_widget, params: default_params.merge(widget_index: 99, dashboard_action_name: 'dashboard_user')
      expect(response).to have_http_status(:not_found)
    end
  end
end
