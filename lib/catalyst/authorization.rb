module Catalyst
  module Authorization
    PERMISSIONS_CACHE_TTL = 1.day
    OUT_OF_SCOPE_MESSAGE = "not authorized to perform this action on a record outside your permission scope".freeze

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

      # A user may run an action when their role has a permission for it. The action must also be one the model declares,
      # so a permission left behind for a removed action grants nothing. The record is accepted for the callers' sake:
      # permissions are per model and action, and records are limited by the permission's scope (see policy_scope).
      def allowed?(model_name, _record, action_name)
        return false if model_name.blank? || action_name.blank?
        return false if Catalyst::Model.find_by(name: model_name.to_s)&.find_action(action_name).nil?

        find_permission(model_name, action_name).present?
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

      # The records the user may run the action on: those in the scope chosen for the permission, or none without one.
      def policy_scope(model_name, action_name, relation = nil)
        relation ||= model_name.to_s.constantize
        return relation.none unless allowed?(model_name, relation, action_name)

        scope_name = find_permission(model_name, action_name)&.scope_name
        scope_name.present? ? relation.send(scope_name) : relation.all
      end

      def authorize!(model_name, record, action_name)
        raise NotAuthorizedError unless allowed?(model_name, record, action_name)

        record
      end

      def find_record(scope, id)
        return scope.friendly.find(id) if scope.respond_to?(:friendly)
        return scope.find_by!(formatted_id: id) if id.to_s.match?(/\A[A-Z]+-\d+\z/) && scope.column_names.include?("formatted_id")

        scope.find(id)
      end

      def find_commentable!(type, id)
        model = nearest_model(type)
        raise NotAuthorizedError unless model && allowed?(model.name, model.ar_model, "comments")

        policy_scope(model.name, :show).find_by(id:) || raise(NotAuthorizedError, OUT_OF_SCOPE_MESSAGE)
      end

      # Saves the record and checks it against the permission scope inside the same transaction. The database evaluates
      # the scope exactly as the read path does, so IN subqueries, OR and joins are enforced too. A record outside the
      # scope is rolled back and raises Catalyst::NotAuthorizedError.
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

      private

      # ancestors lists a class before its parents, so an STI subclass uses its own admin model before its parent's.
      def nearest_model(class_name)
        klass = class_name.to_s.safe_constantize
        return unless klass.is_a?(Class)

        klass.ancestors.lazy.filter_map { |ancestor| Catalyst::Model.find_by(name: ancestor.name) }.first
      end

      def ensure_within_scope!(record, scope)
        return unless scope.is_a?(ActiveRecord::Relation) && !scope.where_clause.empty?

        raise NotAuthorizedError, OUT_OF_SCOPE_MESSAGE unless scope.exists?(record.id)
      end
    end
  end
end
