class CmCurrent < ActiveSupport::CurrentAttributes
  attribute :user_permissions, :user_agent, :ip_address, :request_id, :referrer, :request_params,
    :action_type, :action_name, :display_action_cache
  attribute :model_params, :model_actions, default: -> { {} }
end
