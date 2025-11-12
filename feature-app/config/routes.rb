require 'sidekiq/web'

Rails.application.routes.draw do
  mount Sidekiq::Web => '/sidekiq'

  devise_for :users, controllers: {
    sessions: 'users/sessions',
    passwords: 'users/passwords'
  }
  devise_scope :user do
    post 'validate_email', to: 'users/sessions#validate_email'
    get 'sign_in_with_credentials', to: 'users/sessions#sign_in_with_credentials'
    get 'resend_otp', to: 'users/sessions#resend_otp'
    post 'validate_credentials', to: 'users/sessions#validate_credentials'
    get 'send_reset_password_email', to: 'users/sessions#send_reset_password_email'
    get 'reset_password_otp', to: 'users/sessions#reset_password_otp'
    post 'validate_reset_password_otp', to: 'users/sessions#validate_reset_password_otp'
    post 'update_password', to: 'users/sessions#update_password'
  end

  mount CmAdmin::Engine => '/cm_admin'
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Defines the root path route ("/")
  # root "articles#index"
  root 'cm_admin/static#index'

  get :health_check, to: 'application#health_check'
end
