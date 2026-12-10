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
    resources :orders, only: [ :index, :show, :update ] do
      resources :transitions, only: :create, controller: "order_transitions"
      resources :refunds, only: :create
    end
    resources :payment_proofs, only: [] do
      member do
        post :approve
        post :reject
        get :file
      end
    end
    resource :production_list, only: :show
    resource :packing_list, only: [ :show, :update ]
    resources :products, except: :show
    get "seasonal", to: "seasonal#show", as: :seasonal
    post "seasonal", to: "seasonal#create"
    resources :batches, except: :destroy do
      member { post :lifecycle }
      resources :fulfillment_dates, only: [ :create, :update, :destroy ]
      resources :batch_products, only: [ :create, :update, :destroy ]
    end
    resource :settings, only: [ :show, :update ]
  end
end
