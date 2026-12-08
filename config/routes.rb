Rails.application.routes.draw do
  root "home#show"

  namespace :api do
    resources :issues, only: :index
  end
end
