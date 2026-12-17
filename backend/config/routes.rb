Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  mount ActionCable.server => "/cable"

  namespace :api do
    get "health", to: "health#show"
    resources :users, only: [ :create ]
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy"
    get "me", to: "me#show"
    patch "me", to: "me#update"
    delete "me", to: "me#destroy"
    resources :rooms, only: [ :index, :show, :create, :update, :destroy ] do
      resources :invitations, only: [ :create ]
      resources :irritations, only: [ :create ]
      resources :messages, only: [ :index, :create ] do
        post :preview, on: :collection
      end
    end
    get "invitations/:token", to: "invitations#show"
    post "invitations/:token/join", to: "invitations#join"
    post "trial/preview", to: "trials#preview"
    post "trial/reply", to: "trials#reply"
  end
end
