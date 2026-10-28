class CmCurrent < ActiveSupport::CurrentAttributes
  attribute :user_permissions, :user_agent, :ip_address, :request_id, :referrer, :request_params,
    :action_type, :action_name

  # Always keep permissions in an indexed, in-memory representation. Callers
  # may still assign an ActiveRecord relation; it is loaded once here instead of
  # issuing a query for every authorization check.
  def user_permissions=(permissions)
    super(CmAdmin::PermissionSet.wrap(permissions))
  end
end
