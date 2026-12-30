class Catalyst::Current < ActiveSupport::CurrentAttributes
  attribute :user_permissions, :user_agent, :ip_address, :request_id, :referrer, :request_params,
    :action_type, :action_name, :mcp_view
  attribute :model_params, :model_actions, :declared_scopes, default: -> { {} }
end
