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
        ::CmCurrent.user_permissions = Array(cm_permissions)
        # Every bucket derives from the loaded permissions, so clear them all
        # to prevent stale answers after permissions are reloaded.
        CmAdmin::RequestCache.clear
      end

      def find_permission(model_name, action_name, scope_name = nil)
        return if ::CmCurrent.user_permissions.blank?

        candidates = permissions_by_action[[model_name.to_s, action_name.to_s]]
        return if candidates.blank?
        return candidates.first if scope_name.blank?

        candidates.find { |permission| permission.scope_name == scope_name.to_s }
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
        cache_key = allowed_cache_key(model_name, record, action_name, missing)
        return check_allowed?(model_name, record, action_name, missing) if cache_key.nil?

        CmAdmin::RequestCache.fetch(:policy_checks, cache_key) { check_allowed?(model_name, record, action_name, missing) }
      end

      def display_action?(model_name, action, record = nil)
        return false if action.blank? || action.name.blank? || action.action_type.to_s == "tab_scoped"
        return false unless allowed?(model_name, model_name.constantize, action.name)

        record_in_scope = if action.route_type.to_s == "collection"
          collection_action_in_scope?(model_name, action.name)
        else
          member_record_in_scope?(model_name, action.name, record)
        end

        record_in_scope && action.display_if.call(record)
      end

      def policy_scope(model_name, action_name, relation = nil, missing: :raise)
        return resolve_policy_scope(model_name, action_name, relation, missing) if relation

        scoped = CmAdmin::RequestCache.fetch(:policy_scopes, [model_name.to_s, action_name.to_s, missing]) do
          resolve_policy_scope(model_name, action_name, nil, missing)
        end
        # spawn hands each caller its own relation, so records loaded (or
        # mutations chained) by one caller never leak into the next caller's
        # scope within the same request.
        scoped.respond_to?(:spawn) ? scoped.spawn : scoped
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

      def permissions_by_action
        CmAdmin::RequestCache.fetch(:permissions_by_action, :all) do
          ::CmCurrent.user_permissions.group_by { |permission| [permission.ar_model_name, permission.action_name] }
        end
      end

      def check_allowed?(model_name, record, action_name, missing)
        instance = policy(model_name, record)
        return instance.send(:"#{action_name}?") if instance.respond_to?(:"#{action_name}?")

        missing == :allow
      end

      def allowed_cache_key(model_name, record, action_name, missing)
        record_key = if record.is_a?(Class) || record.is_a?(Module)
          record.name
        elsif record.respond_to?(:id) && record.id.present?
          "#{record.class.name}/#{record.id}"
        end
        return if record_key.nil?

        [model_name.to_s, record_key, action_name.to_s, missing]
      end

      def member_record_in_scope?(model_name, action_name, record)
        return false unless record&.persisted?

        scoped_model = policy_scope(model_name, action_name)
        return true if unconstrained_scope?(scoped_model)

        CmAdmin::RequestCache.fetch(:record_in_scope, [model_name.to_s, action_name.to_s, record.id]) do
          scoped_model.exists?(record.id)
        end
      end

      def collection_action_in_scope?(model_name, action_name)
        CmAdmin::RequestCache.fetch(:collection_action_in_scope, [model_name.to_s, action_name.to_s]) do
          scoped_model = policy_scope(model_name, action_name)
          # An unconstrained scope answers without a query, so collection
          # actions (New, Export…) stay visible even on an empty table;
          # constrained scopes still hide them when no record matches.
          unconstrained_scope?(scoped_model) || scoped_model.exists?
        end
      end

      def unconstrained_scope?(relation)
        relation.is_a?(ActiveRecord::Relation) &&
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

      def resolve_policy_scope(model_name, action_name, relation, missing)
        relation ||= model_name.to_s.constantize
        klass = scope_class(model_name, action_name)
        return relation.none if missing == :none && klass.nil?
        return relation.none if missing == :none && ::Current.user.try(:cm_role).nil?
        return klass.new(::Current.user, relation).resolve if klass

        raise NameError, "uninitialized constant CmAdmin::#{model_name}Policy#{action_name.to_s.classify}Scope"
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
