require 'rails_helper'

RSpec.describe Users::PasswordsController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:user) { FactoryBot.create(:user) }

  before do
    request.env['devise.mapping'] = Devise.mappings[:user]
  end

  describe 'GET #edit' do
    it 'renders the reset form for a valid, unexpired token' do
      user.update_columns(reset_password_token: 'valid-token', reset_password_sent_at: 5.minutes.ago)

      get :edit, params: { reset_password_token: 'valid-token' }

      expect(response).to have_http_status(:ok)
      expect(assigns(:email)).to eq(user.email)
    end

    it 'rejects an unknown reset token' do
      get :edit, params: { reset_password_token: 'missing-token' }

      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq('Invalid Password Token')
    end

    it 'rejects an expired reset token' do
      user.update_columns(reset_password_token: 'expired-token', reset_password_sent_at: 31.minutes.ago)

      get :edit, params: { reset_password_token: 'expired-token' }

      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq('Token expired')
    end
  end

  describe 'PATCH #update' do
    let(:reset_token) { 'valid-token' }

    before do
      user.update_columns(reset_password_token: reset_token, reset_password_sent_at: 5.minutes.ago)
    end

    it 'requires both password fields' do
      patch :update, params: {
        reset_password_token: reset_token,
        password: '',
        password_confirmation: ''
      }

      expect(response).to have_http_status(:found)
      expect(flash[:alert]).to eq('Password and Confirm Password are required')
    end

    it 'updates the password and clears the reset token' do
      patch :update, params: {
        reset_password_token: reset_token,
        password: 'NewPass1!',
        password_confirmation: 'NewPass1!'
      }

      expect(response).to have_http_status(:found)
      expect(user.reload.valid_password?('NewPass1!')).to be true
      expect(user.reset_password_token).to be_nil
      expect(flash[:notice]).to include('Password updated successfully')
    end

    it 'rejects passwords that fail complexity validation' do
      patch :update, params: {
        reset_password_token: reset_token,
        password: 'weak',
        password_confirmation: 'weak'
      }

      expect(response).to have_http_status(:found)
      expect(user.reload.valid_password?('weak')).to be false
      expect(flash[:alert]).to include('must contain at least one uppercase letter')
    end
  end
end
