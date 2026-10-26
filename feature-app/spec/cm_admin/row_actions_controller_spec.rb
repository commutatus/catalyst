require 'rails_helper'

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { { use_route: 'cm_admin/demo_forms' } }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: 'Draft Record', age: 25, user: user) }

  before do
    sign_in user
  end

  describe 'GET #row_actions' do
    context 'when referrer contains a cm_bc breadcrumb chain' do
      let(:request_params) do
        merge_params(id: demo_form.id,
                     referrer: "/cm_admin/demo_forms?cm_bc[0][model]=demo_form&cm_bc[0][id]=#{demo_form.id}")
      end

      before do
        get :row_actions, params: request_params, format: :turbo_stream
      end

      it 'returns an OK status response' do
        expect(response).to have_http_status(:ok)
      end

      it 'renders an edit link that preserves the cm_bc chain' do
        expect(response.body).to include("/cm_admin/demo_forms/#{demo_form.id}/edit")
        expect(response.body).to include("cm_bc%5B0%5D%5Bmodel%5D=demo_form")
        expect(response.body).to include("cm_bc%5B0%5D%5Bid%5D=#{demo_form.id}")
      end
    end

    context 'when referrer does not contain a cm_bc breadcrumb chain' do
      let(:request_params) { merge_params(id: demo_form.id, referrer: '/cm_admin/demo_forms') }

      before do
        get :row_actions, params: request_params, format: :turbo_stream
      end

      it 'renders an edit link with the referrer but no cm_bc param' do
        expect(response.body).to include("/cm_admin/demo_forms/#{demo_form.id}/edit")
        expect(response.body).to include('referrer=%2Fcm_admin%2Fdemo_forms')
        expect(response.body).not_to include('cm_bc')
      end
    end

    it 'returns a 404 for a missing record' do
      get :row_actions, params: merge_params(id: 999_999, referrer: '/cm_admin/demo_forms'), format: :turbo_stream
      expect(response).to have_http_status(:not_found)
    end

    context 'when requested as a turbo stream' do
      before do
        get :row_actions, params: merge_params(id: demo_form.id, referrer: '/cm_admin/demo_forms'), format: :turbo_stream
      end

      it 'returns a turbo stream that updates the row actions list' do
        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq('text/vnd.turbo-stream.html')
        expect(response.body).to include('turbo-stream')
        expect(response.body).to include("row-actions-#{demo_form.id}")
      end
    end
  end
end
