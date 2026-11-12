module CmAdmin
  module Authorization
    PERMISSIONS_CACHE_TTL = 1.day
    OUT_OF_SCOPE_MESSAGE = "not authorized to perform this action on a record outside your permission scope".freeze

    class << self
      def load_permissions(user = ::Current.user)
        cm_role = user.cm_role if user.respond_to?(:cm_role)
        return if cm_role.blank?

        cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: PERMISSIONS_CACHE_TTL) do
          cm_role.cm_permissions
        end
        ::CmCurrent.user_permissions = cm_permissions || []
      end

      def find_permission(model_name, action_name, scope_name = nil)
        conditions = {ar_model_name: model_name.to_s, action_name: action_name.to_s}
        conditions[:scope_name] = scope_name if scope_name.present?
        ::CmCurrent.user_permissions.find_by(conditions)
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
        return false unless allowed?(model_name, model_name.constantize, action.name)

        scoped_model = policy_scope(model_name, action.name).select(:id)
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

      # Write actions must not move a record outside the `where` constraints of the user's permission scope.
      def ensure_within_scope!(record, scope)
        return unless scope.is_a?(ActiveRecord::Relation)

        constraints = scope.scope_for_create.stringify_keys
        if constraints.empty?
          raise ::Pundit::NotAuthorizedError, OUT_OF_SCOPE_MESSAGE unless scope.where_clause.empty?

          return
        end

        constraints.each do |attribute, expected|
          record_value = record[attribute]
          next if record_value.nil? && record.new_record?
          next if record_value == record.class.type_for_attribute(attribute).cast(expected)

          raise ::Pundit::NotAuthorizedError, OUT_OF_SCOPE_MESSAGE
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

      def replace_constant(namespace, name, value)
        namespace.send(:remove_const, name) if namespace.const_defined?(name, false)
        namespace.const_set(name, value)
      end
    end
  end
end
