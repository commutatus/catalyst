module CmAdmin
  # Caches authorization lookups repeated across a request (sidebar, navbar, row menus).
  # Stored in CmCurrent so values die with the request; keys include the user id.
  # CmAdmin::Authorization.load_permissions calls .clear since all buckets derive from loaded permissions.
  #
  # policy_checks answers are keyed by model/record/action, not by record state, so a
  # state-dependent policy (e.g. approve? checked after an update re-rendered in the same
  # request) can return a stale answer. Call CmAdmin::RequestCache.clear after in-request
  # writes that policies depend on.
  module RequestCache
    BUCKETS = {
      permissions_by_action: "CmPermission rows grouped by [model, action]; avoids a find_by per permission check",
      policy_checks: "Pundit answers per model, record and action; avoids rebuilding the policy for each menu item",
      policy_scopes: "resolved policy-scope relations per model and action",
      collection_action_in_scope: "whether a collection action (New, Export…) has any in-scope record; one EXISTS per action",
      record_in_scope: "whether a record is inside an action's scope; one EXISTS per record and action"
    }.freeze

    class << self
      def fetch(bucket, key, user_scoped: true)
        entries = bucket_for(bucket)
        cache_key = user_scoped ? [::Current.user.try(:id), *Array(key)] : Array(key)
        return entries[cache_key] if entries.key?(cache_key)

        entries[cache_key] = yield
      end

      def clear
        ::CmCurrent.request_cache = nil
      end

      private

      def bucket_for(bucket)
        raise ArgumentError, "unknown CmAdmin::RequestCache bucket #{bucket.inspect}" unless BUCKETS.key?(bucket)

        (::CmCurrent.request_cache ||= {})[bucket] ||= {}
      end
    end
  end
end
