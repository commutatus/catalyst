Rails.application.routes.draw do
  mount Lookbook::Engine => '/' if defined?(Lookbook::Engine)
end
