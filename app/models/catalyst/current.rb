class Catalyst::Current < ActiveSupport::CurrentAttributes
  attribute :user_permissions, :user_agent, :ip_address, :request_id, :referrer, :request_params,
    :action_type, :action_name
  attribute :model_params, :model_actions, default: -> { {} }
  # Stored extensions (Catalyst::Extensions) are merged into models only while extensions_active is set for the request.
  attribute :extensions_active, :extension_rows
  attribute :extension_overlays, default: -> { {} }
end
