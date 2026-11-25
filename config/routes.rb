CmAdmin::Engine.routes.draw do
  controller "static" do
    get "/", action: "index"
    get "/access-denied", action: "error_403"
  end

  controller "exports" do
    post "/send_export_email", action: "send_export_email"
  end

  scope :webhooks do
    post ":service/:event_id", to: CmAdmin::WebhookRouter, as: :webhook_event
    post ":service", to: CmAdmin::WebhookRouter, as: :webhook
  end

  scope :cm_api, as: :cm_api do
    post "cm_support_tickets/:id/sync_comment", to: "/cm_api/cm_support_tickets#sync_comment"
    post "cm_support_tickets/sync_ticket", to: "/cm_api/cm_support_tickets#sync_ticket"
    post "cm_support_tickets/:id/update_ticket", to: "/cm_api/cm_support_tickets#update_ticket"
    delete "clear_progressive_form", to: "resource#clear_progressive_form", as: :clear_progressive_form
  end

  controller "global_search" do
    get "/global_search", action: "search", as: "global_search"
  end

  match "/mcp", to: "mcp#handle", via: %i[get post delete], as: :mcp if CmAdmin.config.mcp_enabled

  if CmAdmin.config.hotwire_native_enabled
    get "hotwire_native/:platform", to: "hotwire_native#path_configuration", as: :hotwire_native_path_configuration,
      constraints: {platform: Regexp.union(CmAdmin::HotwireNative::PathConfiguration::PLATFORMS)}, defaults: {format: :json}
  end

  if CmAdmin::Mcp::Oauth.enabled?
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

  # Defining action routes for each model
  CmAdmin.config.cm_admin_models.each do |model|
    scope model.name.tableize do
      send(:get, "ct_page_views", to: "#{model.name.underscore}#list_ct_page_view",
        as: "ct_page_view_#{model.name.underscore}")
      send(:post, "ct_page_views", to: "#{model.name.underscore}#create_ct_page_view",
        as: "create_ct_page_view_#{model.name.underscore}")
      send(:delete, "ct_page_views/:id", to: "#{model.name.underscore}#destroy_ct_page_view",
        as: "destroy_ct_page_view_#{model.name.underscore}")
      send(:put, "ct_page_views/:id", to: "#{model.name.underscore}#update_ct_page_view",
        as: "update_ct_page_view_#{model.name.underscore}")
      send(:post, "ct_page_views/:id/duplicate", to: "#{model.name.underscore}#duplicate_ct_page_view",
        as: "duplicate_ct_page_view_#{model.name.underscore}")
      send(:get, "fetch_drawer", to: "#{model.name.underscore}#fetch_drawer", as: "cm_fetch_drawer_#{model.name.underscore}")
      send(:get, ":id/row_actions", to: "#{model.name.underscore}#row_actions", as: "cm_row_actions_#{model.name.underscore}")
      send(:get, ":id/custom_action_modal/:action_name", to: "#{model.name.underscore}#custom_action_modal",
        as: "cm_custom_action_modal_#{model.name.underscore}")

      model.available_actions.sort_by(&:name).each do |act|
        next if act.action_type.to_s == "tab_scoped"

        if act.name == "history"
          send(:get, ":id/history", to: "#{model.name.underscore}#history", as: "cm_history_#{model.name.underscore}")
        elsif act.name == "import"
          post_import_path = (act.route_type&.to_sym == :member) ? ":id/import" : "import"
          send(:get, "import", to: "#{model.name.underscore}#import_form", as: "cm_import_form_#{model.name.underscore}")
          send(:post, post_import_path, to: "#{model.name.underscore}#import", as: "cm_import_#{model.name.underscore}")
        elsif act.action_type.to_s == "dashboard"
          send(act.verb, act.path.present? ? act.path : act.name, to: "#{model.name.underscore}##{act.name}",
            as: "cm_#{act.name}_#{model.name.underscore}")
          send(:get, "#{act.name}/widget/:widget_id", to: "#{model.name.underscore}#cm_dashboard_widget",
            as: "cm_dashboard_widget_#{model.name.underscore}_#{act.name}",
            defaults: {dashboard_action_name: act.name})
        else
          send(act.verb, act.path.present? ? act.path : act.name, to: "#{model.name.underscore}##{act.name}",
            as: "cm_#{act.name}_#{model.name.underscore}")
        end
      end
    end
  end
end
