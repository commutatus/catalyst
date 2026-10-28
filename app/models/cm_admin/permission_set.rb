module CmAdmin
  # Immutable, in-memory index of the permissions for the current request.
  #
  # Permissions are loaded once (and cached per role as plain hashes, not
  # ActiveRecord objects) and indexed by [ar_model_name, action_name] so
  # authorization checks never issue a query for every sidebar entry, table
  # cell, or action button.
  class PermissionSet
    include Enumerable

    CACHE_TTL = 1.day
    PERMISSION_COLUMNS = %i[id cm_role_id ar_model_name action_name scope_name action_display_name].freeze

    # Immutable value object so callers cannot mutate the cached data.
    Permission = Data.define(*PERMISSION_COLUMNS) do
      def self.from(record)
        return record if record.is_a?(self)

        new(**PERMISSION_COLUMNS.to_h { |column| [column, read_attribute(record, column)] })
      end

      def self.read_attribute(record, column)
        if record.respond_to?(column)
          record.public_send(column)
        elsif record.respond_to?(:[])
          record[column] || record[column.to_s]
        end
      end

      def to_h
        super.transform_keys(&:to_sym)
      end
    end

    class << self
      def wrap(permissions)
        return permissions if permissions.is_a?(self)
        return new if permissions.nil?

        new(permissions)
      end

      def for_role(cm_role)
        return new if cm_role.blank?

        new(fetch_permissions(cm_role))
      end

      def cache_key(cm_role)
        version = if cm_role.has_attribute?(:permissions_version)
          cm_role.permissions_version
        else
          cm_role.updated_at&.to_f
        end
        updated_at = cm_role.updated_at&.to_f

        "cm_permissions:v2:#{cm_role.id}:#{version}:#{updated_at}"
      end

      private

      def fetch_permissions(cm_role)
        Rails.cache.fetch(cache_key(cm_role), expires_in: CACHE_TTL) do
          load_permissions(cm_role)
        end
      rescue => e
        # A broken or unavailable cache must never take authorization down.
        Rails.logger&.warn("CmAdmin permission cache read failed: #{e.class}: #{e.message}")
        load_permissions(cm_role)
      end

      def load_permissions(cm_role)
        cm_role.cm_permissions.pluck(*PERMISSION_COLUMNS).map do |row|
          PERMISSION_COLUMNS.zip(row).to_h
        end
      end
    end

    def initialize(permissions = [])
      @permissions = Array(permissions).map { |permission| Permission.from(permission) }.freeze
      @index = @permissions.index_by { |permission| [permission.ar_model_name.to_s, permission.action_name.to_s] }.freeze
    end

    def find_by(conditions = {})
      conditions = conditions.to_h.symbolize_keys
      permission = @index[[conditions[:ar_model_name].to_s, conditions[:action_name].to_s]]
      return if permission.nil?
      return if conditions.key?(:scope_name) && permission.scope_name != conditions[:scope_name]

      permission
    end

    def where(conditions = {})
      conditions = conditions.to_h.symbolize_keys
      self.class.new(select { |permission| conditions.all? { |key, value| permission.public_send(key).to_s == value.to_s } })
    end

    def exists?(conditions = nil)
      return !empty? if conditions.nil?

      find_by(conditions).present?
    end

    def each(&)
      @permissions.each(&)
    end

    def empty?
      @permissions.empty?
    end

    def size
      @permissions.size
    end
    alias_method :length, :size

    def first(...)
      @permissions.first(...)
    end

    def last(...)
      @permissions.last(...)
    end

    def to_a
      @permissions
    end
    alias_method :to_ary, :to_a

    def inspect
      "#<#{self.class.name} size=#{size}>"
    end
  end
end
