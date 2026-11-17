module CmAdmin
  module Authorization
    PERMISSIONS_CACHE_TTL = 1.day
    OUT_OF_SCOPE_MESSAGE = "not authorized to perform this action on a record outside your permission scope".freeze

    class << self
      def load_permissions(user = ::Current.user)
        cm_role = user.cm_role if user.respond_to?(:cm_role)
        return if cm_role.blank?

        cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: PERMISSIONS_CACHE_TTL) do
          cm_role.cm_permissions.to_a
        end
        ::CmCurrent.user_permissions = cm_permissions || []
      end

      def find_permission(model_name, action_name, scope_name = nil)
        conditions = {ar_model_name: model_name.to_s, action_name: action_name.to_s}
        conditions[:scope_name] = scope_name if scope_name.present?
        ::CmCurrent.user_permissions.find do |permission|
          conditions.all? { |key, value| permission.public_send(key) == value }
        end
      end

      def policy_class(model_name)
        "CmAdmin::#{model_name}Policy".safe_constantize
      end

      def scope_class(model_name, action_name)
        "CmAdmin::#{model_name}Policy#{action_name.to_s.classify}Scope".safe_constantize
      end

      def policy(model_name, record)
        policy_class(model_name)&.new(::Current.user, record)
      end

      def allowed?(model_name, record, action_name, missing: :deny)
        instance = policy(model_name, record)
        return instance.send(:"#{action_name}?") if instance.respond_to?(:"#{action_name}?")

        missing == :allow
      end

      def display_action?(model_name, action, record = nil)
        return false if action.blank? || action.name.blank? || action.action_type.to_s == "tab_scoped"
        return false unless cached_action_allowed?(model_name, action.name)

        scoped_model = policy_scope(model_name, action.name).select(:id)
        record_in_scope = if action.route_type.to_s == "collection"
          cached_collection_in_scope?(model_name, action.name, scoped_model)
        else
          member_record_in_scope?(model_name, action.name, scoped_model, record)
        end

        record_in_scope && action.display_if.call(record)
      end

      def policy_scope(model_name, action_name, relation = nil, missing: :raise)
        relation ||= model_name.to_s.constantize
        klass = scope_class(model_name, action_name)
        return relation.none if missing == :none && klass.nil?
        return relation.none if missing == :none && ::Current.user.try(:cm_role).nil?
        return klass.new(::Current.user, relation).resolve if klass

        raise NameError, "uninitialized constant CmAdmin::#{model_name}Policy#{action_name.to_s.classify}Scope"
      end

      def authorize!(model_name, record, action_name, missing: :allow)
        klass = policy_class(model_name)
        return ::Pundit.authorize(::Current.user, record, :"#{action_name}?", policy_class: klass) if klass

        raise ::Pundit::NotAuthorizedError if missing == :deny
      end

      def find_record(scope, id)
        return scope.friendly.find(id) if scope.respond_to?(:friendly)
        return scope.find_by!(formatted_id: id) if id.to_s.match?(/\A[A-Z]+-\d+\z/) && scope.column_names.include?("formatted_id")

        scope.find(id)
      end

      # Saves the record and checks it against the permission scope inside the same transaction. The database evaluates
      # the scope exactly as the read path does, so IN subqueries, OR and joins are enforced too. A record outside the
      # scope is rolled back and raises Pundit::NotAuthorizedError.
      #
      # This replaces the old pre-save check. That check turned the scope into attribute values with scope_for_create,
      # which keeps only equality conditions, so IN subqueries, OR and joins were silently dropped. An empty result was
      # treated as "no restriction", so out-of-scope creates and moves were allowed. Checking the saved row in the
      # database avoids the translation entirely.
      def save_within_scope(record, scope)
        record.class.transaction(requires_new: true) do
          next false unless record.save

          ensure_within_scope!(record, scope)
          true
        end
      end

      def define_policies(ar_model, available_actions)
        if available_actions.present?
          klass = Class.new(ApplicationPolicy) do
            include CmAdmin::PermissionHelper

            available_actions.each do |action|
              define_method :"#{action.name}?" do
                return false unless Current.user.respond_to?(:cm_role_id)
                return false if Current.user.cm_role.nil?
                return false if CmCurrent.user_permissions.empty?

                has_access_to?(ar_model, action)
              end
            end
          end
        end
        policy = replace_constant(CmAdmin, "#{ar_model.name}Policy", klass)

        available_actions.each do |action|
          next if %w[custom_action_modal custom_action].include?(action.name)

          klass = Class.new(policy) do
            def initialize(user, scope)
              @user = user
              @scope = scope
            end

            define_method :resolve do
              # action_name = Current.request_params.dig("action")
              permission = find_permission_by(ar_model, action)
              if permission.present? && permission.scope_name.present?
                scope.send(permission.scope_name)
              else
                scope.all
              end
            end

            private

            attr_reader :user, :scope
          end
          replace_constant(CmAdmin, "#{ar_model.name}Policy#{action.name.classify}Scope", klass)
          replace_constant(policy, "#{action.name.classify}Scope", klass)
        end
      end

      private

      def display_action_cache
        ::CmCurrent.display_action_cache ||= {}
      end

      def memoize_display_check(*key)
        cache = display_action_cache
        return cache[key] if cache.key?(key)

        cache[key] = yield
      end

      def cached_action_allowed?(model_name, action_name)
        memoize_display_check(:allowed, model_name.to_s, action_name.to_s) do
          allowed?(model_name, model_name.constantize, action_name)
        end
      end

      def member_record_in_scope?(model_name, action_name, scoped_model, record)
        return false unless record&.persisted?
        return true if unconstrained_scope?(scoped_model)

        memoize_display_check(:member_scope, model_name.to_s, action_name.to_s, record.id) do
          scoped_model.exists?(record.id)
        end
      end

      def cached_collection_in_scope?(model_name, action_name, scoped_model)
        memoize_display_check(:collection_scope, model_name.to_s, action_name.to_s) do
          scoped_model.exists?
        end
      end

      def unconstrained_scope?(relation)
        relation.where_clause.empty? &&
          relation.joins_values.empty? &&
          relation.left_outer_joins_values.empty? &&
          relation.references_values.empty? &&
          relation.group_values.empty? &&
          relation.having_clause.empty? &&
          !relation.distinct_value &&
          relation.limit_value.nil? &&
          relation.offset_value.nil? &&
          relation.from_clause.empty?
      end

      def ensure_within_scope!(record, scope)
        return unless scope.is_a?(ActiveRecord::Relation) && !scope.where_clause.empty?

        raise ::Pundit::NotAuthorizedError, OUT_OF_SCOPE_MESSAGE unless scope.exists?(record.id)
      end

      def replace_constant(namespace, name, value)
        namespace.send(:remove_const, name) if namespace.const_defined?(name, false)
        namespace.const_set(name, value)
      end
    end
  end
end
