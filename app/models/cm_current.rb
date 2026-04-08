class CmCurrent < ActiveSupport::CurrentAttributes
  attribute :user_permissions, :user_agent, :ip_address, :request_id, :referrer, :request
end
