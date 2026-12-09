Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Registrations are skipped on purpose: devise_for would also create
  # PATCH/PUT/DELETE /api/v1/signup (update/delete account with just a token, no password).
  # Account changes go through Api::V1::UsersController instead; only signup is exposed here.
  devise_for :users, path: "api/v1", path_names: {
    sign_in: "login",
    sign_out: "logout"
  },
             controllers: { sessions: "users/sessions" },
             skip: [ :registrations ]

  devise_scope :user do
    post "api/v1/signup", to: "users/registrations#create", as: :user_registration
  end

  # ERB desktop frontend (app/controllers/web): HTML pages with a session cookie login.
  # Same database and models as the API; the React app on :5173 keeps using /api/v1 + JWT.
  scope module: :web do
    root "home#index"

    get "login", to: "sessions#new"
    post "login", to: "sessions#create"
    delete "logout", to: "sessions#destroy"
    get "signup", to: "registrations#new"
    post "signup", to: "registrations#create"

    get "room", to: "rooms#main", as: :main_room
    resources :rooms, only: [ :show ] do
      resources :messages, only: [ :create ], controller: "room_messages"
    end
    resources :chats, only: [ :index, :show, :create ] do
      resources :messages, only: [ :create ]
    end
    resources :people, only: [ :index ]
  end

  namespace :api do
    namespace :v1 do
      resources :users, only: [ :index, :show, :update, :destroy ] do
        # PUT (multipart, field "avatar") uploads/replaces, DELETE goes back to initials
        resource :avatar, only: [ :update, :destroy ]
      end
      resources :chats, only: [ :index, :show, :create ] do
        resources :messages, only: [ :index, :create ]
      end
      resources :rooms, only: [ :index, :show ] do
        resources :messages, only: [ :index, :create ], controller: "room_messages"
      end
    end
  end
end
