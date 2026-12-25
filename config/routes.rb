require "sidekiq/web"

Rails.application.routes.draw do
  protected_sidekiq_web = Rack::Builder.new do
    use Rack::Auth::Basic, "Sidekiq" do |username, password|
      # Credentials are the canonical production login. Environment variables
      # remain a fallback for installations that have not added these keys yet.
      sidekiq_web_username = Rails.application.credentials.dig(:sidekiq, :web_username).presence || ENV["SIDEKIQ_WEB_USERNAME"]
      sidekiq_web_password = Rails.application.credentials.dig(:sidekiq, :web_password).presence || ENV["SIDEKIQ_WEB_PASSWORD"]

      next false if sidekiq_web_username.blank? || sidekiq_web_password.blank?

      ActiveSupport::SecurityUtils.secure_compare(username.to_s, sidekiq_web_username.to_s) &
        ActiveSupport::SecurityUtils.secure_compare(password.to_s, sidekiq_web_password.to_s)
    end

    run Sidekiq::Web
  end

  get "robots.txt", to: "public_assets#robots", defaults: { format: :txt }
  get "sitemap.xml", to: "public_assets#sitemap", defaults: { format: :xml }
  get "/news", to: "public_pages#news"
  get "/news/:id", to: "public_pages#article", constraints: { id: /[0-9]+/ }
  get "/games/:id", to: "public_pages#game", constraints: { id: /[0-9]+/ }

  get "up" => "rails/health#show", as: :rails_health_check
  mount ActionCable.server => "/cable"
  mount protected_sidekiq_web, at: "/sidekiq"

  namespace :api do
    resource :session, only: %i[show create destroy]
    resource :registration, only: :create
    resource :profile, only: %i[show update] do
      get :nickname_check, on: :collection
      get :prime_overlaps, on: :collection
    end
    resources :shards, only: %i[index create] do
      get :world, on: :member
      post :enter, on: :member
      delete :leave, on: :member
      resources :chat_messages, only: %i[index create], controller: "shard_chat_messages"
    end
    get "games/:game_id/prime_overlaps", to: "games#prime_overlaps"
    get "games/:game_id/public_prime_overlaps", to: "games#public_prime_overlaps"
    post "games/:game_id/shard", to: "shards#create"
    delete "games/:game_id/follow", to: "games#unfollow"
    get "games/search", to: "games#search"
    get "games/:game_id/intelligence", to: "game_intelligence#show"
    resource :dashboard, only: :show, controller: :dashboard
    resources :payment_transactions, path: "payments", only: %i[create show]
    resources :news, only: %i[index show] do
      get :image, on: :member
      get :preview_image, on: :member
      get "body_image/:index", action: :body_image, on: :member
      post :bookmark_game, on: :member
      delete :unbookmark_game, on: :member
      post :reads, on: :collection
    end

    namespace :admin do
      resources :games, only: %i[index show destroy]
      get "game_intelligence", to: "game_intelligence#index"
      post "game_intelligence/source", to: "game_intelligence#save_source"
      post "game_intelligence/profile", to: "game_intelligence#save_profile"
      delete "game_intelligence/profile/:id", to: "game_intelligence#delete_profile"
      post "game_intelligence/alias", to: "game_intelligence#save_alias"
      delete "game_intelligence/alias/:id", to: "game_intelligence#delete_alias"
      post "game_intelligence/review/:id", to: "game_intelligence#resolve_review"
      post "game_intelligence/recognize/:id", to: "game_intelligence#recognize"
      delete "game_intelligence/review/:id", to: "game_intelligence#dismiss_review"
      post "game_intelligence/run/:id", to: "game_intelligence#retry_run"
      post "game_intelligence/steam_candidate/:game_id", to: "game_intelligence#select_steam_candidate"
        post "game_intelligence/steam_skip/:game_id", to: "game_intelligence#skip_steam_lookup"
      post "news_queue/kick", to: "news_queue#kick"
      resources :users, only: %i[index update destroy]
      resources :tariffs, only: %i[index create update destroy]
      resources :news_sources do
        post :crawl, on: :member
        resources :news_sections, only: %i[create update destroy]
      end
    end
  end

  post "payments/yoomoney/notifications", to: "yoo_money_notifications#create", as: :yoo_money_notifications
  # Legacy YooMoney webhook path seen in logs.
  post "api/v1/inb", to: "yoo_money_notifications#create"
end
