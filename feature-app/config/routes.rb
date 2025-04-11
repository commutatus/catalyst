require 'sidekiq/web'

Rails.application.routes.draw do
  mount Sidekiq::Web => '/sidekiq'

  devise_for :users, controllers: {
    sessions: 'users/sessions'
  }
  devise_scope :user do
    post 'users/validate_email', to: 'users/sessions#validate_email', as: :validate_email
    get 'sign_in_with_credentials', to: 'users/sessions#sign_in_with_credentials', as: :sign_in_with_credentials
    get 'resend_otp', to: 'users/sessions#resend_otp'
    post 'validate_credentials', to: 'users/sessions#validate_credentials'
  end

  mount CmAdmin::Engine => '/cm_admin'
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Defines the root path route ("/")
  # root "articles#index"
  root 'cm_admin/static#index'

  get :health_check, to: 'application#health_check'
end
