require "catalyst/sidekiq_web"

Catalyst::Engine.routes.draw do
  mount Catalyst::SidekiqWeb => "/sidekiq"

  controller "static" do
    get "/", action: "index", as: :root
    get "/access-denied", action: "error_403"
  end

  controller "exports" do
    post "/send_export_email", action: "send_export_email"
  end

  scope :webhooks do
    post ":service/:event_id", to: Catalyst::WebhookRouter, as: :webhook_event
    post ":service", to: Catalyst::WebhookRouter, as: :webhook
  end

  get "omni_channel/inbox", to: "omni_channel/inbox#show", as: :ct_omni_inbox

  namespace :omni_channel do
    get "new_message", to: "inbox#new_message", as: :new_message
    get "nav_badge", to: "inbox#nav_badge", as: :nav_badge
    get "conversations", to: "conversations#index", as: :conversations_list
    get "conversations/:id", to: "conversations#show", as: :conversation
    post "conversations/:id/mark_unread", to: "conversations#mark_unread", as: :mark_unread_conversation
    post "conversations", to: "conversations#create", as: :conversations
    post "conversations/:conversation_id/messages", to: "messages#create", as: :conversation_messages
    post "conversations/:conversation_id/messages/:id/retry", to: "messages#resend", as: :conversation_message_retry
    get "conversations/:conversation_id/messages/:id/edit", to: "messages#edit", as: :edit_conversation_message
    get "conversations/:conversation_id/draft", to: "drafts#show", as: :conversation_draft
    put "conversations/:conversation_id/draft", to: "drafts#upsert"
    get "draft", to: "drafts#show", as: :draft
    put "draft", to: "drafts#upsert"
    post "conversations/:conversation_id/members", to: "members#create", as: :conversation_members
    delete "conversations/:conversation_id/members", to: "members#destroy", as: :conversation_member
  end

  scope :ct_api, as: :ct_api do
    post "ct_support_tickets/:id/sync_comment", to: "api/support_tickets#sync_comment"
    post "ct_support_tickets/sync_ticket", to: "api/support_tickets#sync_ticket"
    post "ct_support_tickets/:id/update_ticket", to: "api/support_tickets#update_ticket"
    delete "clear_progressive_form", to: "resource#clear_progressive_form", as: :clear_progressive_form
  end

  scope :email, as: :email do
    get "unsubscribe", to: "email_unsubscriptions#new", as: :unsubscribe
    post "unsubscribe", to: "email_unsubscriptions#create"
  end

  controller "global_search" do
    get "/global_search", action: "search", as: "global_search"
  end

  match "/mcp", to: "mcp#handle", via: %i[get post delete], as: :mcp if Catalyst.config.mcp_enabled

  if Catalyst.config.hotwire_native_enabled
    get "hotwire_native/:platform", to: "hotwire_native#path_configuration", as: :hotwire_native_path_configuration,
      constraints: {platform: Regexp.union(Catalyst::HotwireNative::PathConfiguration::PLATFORMS)}, defaults: {format: :json}
    get "hotwire_native/menu", to: "hotwire_native_menu#show", as: :hotwire_native_menu
  end

  if Catalyst::Mcp::Oauth.enabled?
    get "/.well-known/oauth-protected-resource(/mcp)", to: "oauth_metadata#protected_resource",
      as: :oauth_protected_resource, format: false
    get "/.well-known/oauth-authorization-server", to: "oauth_metadata#authorization_server",
      as: :oauth_authorization_server, format: false

    scope :oauth, as: :oauth do
      get "authorize", to: "oauth_authorizations#new", as: :authorize
      post "authorize", to: "oauth_authorizations#create"
      post "token", to: "oauth_tokens#create", as: :token
      post "revoke", to: "oauth_tokens#revoke", as: :revoke
      post "register", to: "oauth_clients#create", as: :register
    end
  end

  resources :ct_bot_conversations, path: "bot_conversations", only: %i[index new show create] do
    patch :mark_read, on: :member, path: "read"
    resources :ct_bot_messages, path: "messages", only: :create
    resources :ct_bot_artifacts, path: "artifacts", only: [] do
      post :answer, on: :member
      post :confirm, on: :member
    end
  end
  resources :ct_bot_transcriptions, path: "bot_transcriptions", only: :create

  # Custom routes for specific controllers
  scope "requests" do
    get "options", to: "requests#options", as: "requests_options"
  end
  get "fetch_options", to: "fetch_options#index", as: "fetch_options"

  # Defining action routes for each model
  Catalyst.config.catalyst_models.each do |model|
    scope model.route_key do
      send(:get, "ct_page_views", to: "#{model.singular_route_key}#list_ct_page_view",
        as: "ct_page_view_#{model.singular_route_key}")
      send(:post, "ct_page_views", to: "#{model.singular_route_key}#create_ct_page_view",
        as: "create_ct_page_view_#{model.singular_route_key}")
      send(:delete, "ct_page_views/:id", to: "#{model.singular_route_key}#destroy_ct_page_view",
        as: "destroy_ct_page_view_#{model.singular_route_key}")
      send(:put, "ct_page_views/:id", to: "#{model.singular_route_key}#update_ct_page_view",
        as: "update_ct_page_view_#{model.singular_route_key}")
      send(:post, "ct_page_views/:id/duplicate", to: "#{model.singular_route_key}#duplicate_ct_page_view",
        as: "duplicate_ct_page_view_#{model.singular_route_key}")
      send(:get, "fetch_drawer", to: "#{model.singular_route_key}#fetch_drawer", as: "ct_fetch_drawer_#{model.singular_route_key}")
      send(:get, ":id/row_actions", to: "#{model.singular_route_key}#row_actions", as: "ct_row_actions_#{model.singular_route_key}")
      send(:get, ":id/custom_action_modal/:action_name", to: "#{model.singular_route_key}#custom_action_modal",
        as: "ct_custom_action_modal_#{model.singular_route_key}")

      model.available_actions.sort_by(&:name).each do |act|
        next if act.action_type.to_s == "tab_scoped"

        if act.name == "history"
          send(:get, ":id/history", to: "#{model.singular_route_key}#history", as: "ct_history_#{model.singular_route_key}")
        elsif act.name == "import"
          post_import_path = (act.route_type&.to_sym == :member) ? ":id/import" : "import"
          send(:get, "import", to: "#{model.singular_route_key}#import_form", as: "ct_import_form_#{model.singular_route_key}")
          send(:post, post_import_path, to: "#{model.singular_route_key}#import", as: "ct_import_#{model.singular_route_key}")
        elsif act.action_type.to_s == "dashboard"
          send(act.verb, act.path.present? ? act.path : act.name, to: "#{model.singular_route_key}##{act.name}",
            as: "ct_#{act.name}_#{model.singular_route_key}")
          send(:get, "#{act.name}/widget/:widget_id", to: "#{model.singular_route_key}#ct_dashboard_widget",
            as: "ct_dashboard_widget_#{model.singular_route_key}_#{act.name}",
            defaults: {dashboard_action_name: act.name})
        else
          send(act.verb, act.path.present? ? act.path : act.name, to: "#{model.singular_route_key}##{act.name}",
            as: "ct_#{act.name}_#{model.singular_route_key}")
        end
      end
    end
  end
end
