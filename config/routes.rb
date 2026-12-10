Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "home#show"
  get "menu", to: "menu#show"
  get "seasonal", to: "seasonal#show"
  resource :cart, only: :show, path: "order"
  resources :cart_items, only: [ :create, :update, :destroy ]
  resource :checkout, only: [ :new, :create ]
  resources :orders, only: :show, param: :token do
    resource :payment_proof, only: :create
  end
  namespace :admin do
    root "dashboard#show"
    get "login", to: "sessions#new", as: :login
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy", as: :logout
    resources :orders, only: :index
    resource :settings, only: :show
  end
end
