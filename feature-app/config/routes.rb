require "sidekiq/web"

Rails.application.routes.draw do
  mount Sidekiq::Web => "/sidekiq"

  devise_for :users, controllers: {
    sessions: "users/sessions",
    passwords: "users/passwords"
  }
  devise_scope :user do
    post "validate_email", to: "users/sessions#validate_email"
    get "sign_in_with_credentials", to: "users/sessions#sign_in_with_credentials"
    post "validate_credentials", to: "users/sessions#validate_credentials"
    get "resend_otp", to: "users/sessions#resend_otp"
    get "reset_password_email", to: "users/sessions#reset_password_email"
    post "send_reset_password_email", to: "users/sessions#send_reset_password_email"
    post "update_password", to: "users/sessions#update_password"
  end

  mount Catalyst::Engine => "/catalyst"
  # The engine was mounted at /cm_admin before the rename to Catalyst; keep old links and bookmarks working.
  legacy_mount_redirect = redirect { |_params, request| request.fullpath.sub(%r{\A/cm_admin}, "/catalyst") }
  get "/cm_admin", to: legacy_mount_redirect
  get "/cm_admin/*path", to: legacy_mount_redirect, format: false
  if defined?(Lookbook::Engine)
    if Rails.env.review?
      # Review apps are public, so only signed-in reviewers can browse the previews.
      authenticate(:user) { mount Lookbook::Engine, at: "/lookbook" }
    else
      mount Lookbook::Engine, at: "/lookbook"
    end
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Defines the root path route ("/")
  # root "articles#index"
  root "catalyst/static#index"

  get :health_check, to: "application#health_check"
end
