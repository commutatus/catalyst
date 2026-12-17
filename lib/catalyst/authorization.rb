module Catalyst
  module Authorization
    PERMISSIONS_CACHE_TTL = 1.day
    OUT_OF_SCOPE_MESSAGE = "not authorized to perform this action on a record outside your permission scope".freeze

    UndeclaredScopeError = Class.new(StandardError)

    class << self
      def load_permissions(user = ::Current.user)
        ct_role = user.ct_role if user.respond_to?(:ct_role)
        return if ct_role.blank?

        ct_permissions = Rails.cache.fetch("ct_permissions:#{ct_role.cache_key_with_version}", expires_in: PERMISSIONS_CACHE_TTL) do
          ct_role.ct_permissions
        end
        ::Catalyst::Current.user_permissions = ct_permissions || ::Catalyst::Permission.none
      end

      def find_permission(model_name, action_name, scope_name = nil)
        conditions = {ar_model_name: model_name.to_s, action_name: action_name.to_s}
        conditions[:scope_name] = scope_name if scope_name.present?
        ::Catalyst::Current.user_permissions&.find_by(conditions)
      end

      def policy_class(model_name)
        policy_class_name(model_name).safe_constantize
      end

      def scope_class(model_name, action_name)
        scope_class_name(model_name, action_name).safe_constantize
      end

      def policy_class_name(model_name)
        "Catalyst::#{Catalyst::Model.constant_name_for(model_name)}Policy"
      end

      def scope_class_name(model_name, action_name)
        "#{policy_class_name(model_name)}#{action_name.to_s.classify}Scope"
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
        return false unless allowed?(model_name, model_name.constantize, action.name)

        scoped_model = records_for(model_name, action.name).select(:id)
        record_in_scope = if action.route_type.to_s == "collection"
          scoped_model.exists?
        else
          scoped_model.where(id: record.id).exists?
        end

        record_in_scope && action.display_if.call(record)
      end

      def policy_scope(model_name, action_name, relation = nil, missing: :raise)
        relation ||= model_name.to_s.constantize
        klass = scope_class(model_name, action_name)
        return relation.none if missing == :none && klass.nil?
        return relation.none if missing == :none && ::Current.user.try(:ct_role).nil?
        return klass.new(::Current.user, relation).resolve if klass

        raise NameError, "uninitialized constant #{scope_class_name(model_name, action_name)}"
      end

      # The records a user can reach for an action: the permission scope plus the model's default_scopes. Listings also
      # pass the action whose own scopes narrow them. Use policy_scope alone to check a record after saving it, as an
      # edit may move a record out of default_scopes (archiving it, for example).
      def records_for(model_name, action_name, listing: nil, missing: :raise)
        records = policy_scope(model_name, action_name, missing:)
        apply_model_scopes(records, Catalyst::Model.find_by(name: model_name.to_s), listing)
      end

      def apply_model_scopes(records, model, action = nil)
        scopes = (Array(model&.default_scopes) + Array(action&.scopes)).compact.uniq
        scopes.reduce(records) { |scoped, scope| scoped.public_send(scope) }
      end

      def ensure_offered!(action, record)
        raise ::Pundit::NotAuthorizedError unless action.offered_for?(record)
      end

      def apply_permission_scope(relation, permission)
        return relation.all if permission.scope_name.blank? || permission.scope_name == "all"
        return relation.none unless runnable_scope?(permission)

        relation.public_send(permission.scope_name)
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

      def find_commentable!(type, id)
        model = nearest_model(type)
        raise ::Pundit::NotAuthorizedError unless model && allowed?(model.name, model.ar_model, "comments")

        records_for(model.name, :show).find_by(id:) || raise(::Pundit::NotAuthorizedError, OUT_OF_SCOPE_MESSAGE)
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
        policy_name = "#{Catalyst::Model.constant_name_for(ar_model.name)}Policy"
        if available_actions.present?
          klass = Class.new(ApplicationPolicy) do
            include Catalyst::PermissionHelper

            available_actions.each do |action|
              define_method :"#{action.name}?" do
                return false unless ::Current.user.respond_to?(:ct_role_id)
                return false if ::Current.user.ct_role.nil?
                return false if Catalyst::Current.user_permissions.empty?

                has_access_to?(ar_model, action)
              end
            end
          end
        end
        policy = replace_constant(Catalyst, policy_name, klass)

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
              next scope.none if permission.blank?

              Catalyst::Authorization.apply_permission_scope(scope, permission)
            end

            private

            attr_reader :user, :scope
          end
          replace_constant(Catalyst, "#{policy_name}#{action.name.classify}Scope", klass)
          replace_constant(policy, "#{action.name.classify}Scope", klass)
        end
      end

      private

      # Cached per request because visibility checks apply a scope once per action per row. It also means that an
      # undeclared scope is reported once per request.
      def runnable_scope?(permission)
        key = permission.values_at(:ar_model_name, :action_name, :scope_name)
        ::Catalyst::Current.declared_scopes.fetch(key) do
          declared = permission.declared_scope?
          report_undeclared_scope(permission) unless declared
          ::Catalyst::Current.declared_scopes[key] = declared
        end
      end

      def report_undeclared_scope(permission)
        message = "#{permission.scope_name} is not a declared scope of #{permission.ar_model_name}##{permission.action_name}, " \
          "so role #{permission.ct_role_id} sees no records"
        # Logged as well because Rails.error does nothing when the host app has no error subscriber.
        Rails.logger.warn("[catalyst] #{message}")
        Catalyst.report_error(UndeclaredScopeError.new(message), role_id: permission.ct_role_id)
      end

      # ancestors lists a class before its parents, so an STI subclass uses its own admin model before its parent's.
      def nearest_model(class_name)
        klass = class_name.to_s.safe_constantize
        return unless klass.is_a?(Class)

        klass.ancestors.lazy.filter_map { |ancestor| Catalyst::Model.find_by(name: ancestor.name) }.first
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
