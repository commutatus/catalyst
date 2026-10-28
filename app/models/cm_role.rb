class CmRole < ApplicationRecord
  include CmAdmin::CmRole
  include Trackable

  has_many :cm_permissions, dependent: :destroy
  has_many :users, dependent: :nullify, class_name: CmAdmin.config.user_class.to_s

  validates :name, uniqueness: true, presence: true
  validate :valid_default_redirect_path

  has_paper_trail

  def update_permissions(permission_params)
    transaction do
      lock!

      saved = cm_permissions.pluck(:ar_model_name, :action_name, :scope_name)
        .each_with_object({}) do |(model_name, action_name, scope_name), result|
          result[model_name] ||= {}
          result[model_name][action_name] = scope_name
        end

      changes = {}
      deleted = Hash.new { |hash, key| hash[key] = [] }

      permission_params.each do |model_name, action_arr|
        next unless action_arr.respond_to?(:each)

        action_arr.each do |action_name, selected_option|
          next unless selected_option.respond_to?(:key?)

          permission_selected = selected_option.key?("is_checked") || selected_option.key?(:is_checked)
          scope_name = selected_option["scope_name"] || selected_option[:scope_name]
          scope_name = scope_name.to_s.strip if scope_name.present?

          next if saved[model_name].nil? && !permission_selected

          changed = saved[model_name].nil? || saved[model_name][action_name].nil? ||
            saved[model_name][action_name] != scope_name

          # New model introduced or previously unselected permission or scope
          # change, and the permission is selected.
          if changed && permission_selected
            add_permission_change(changes, model_name, action_name, scope_name)
            if action_name == "new"
              add_permission_change(changes, model_name, "create", scope_name)
            elsif action_name == "edit"
              add_permission_change(changes, model_name, "update", scope_name)
            end
          elsif !permission_selected # unselected permission, delete regardless
            deleted[model_name] << action_name
            if action_name == "new"
              deleted[model_name] << "create"
            elsif action_name == "edit"
              deleted[model_name] << "update"
            end
          end
        end
      end

      changes = changes.values
      CmPermission.validate_scopes!(changes)

      deleted.each do |model_name, action_arr|
        cm_permissions.where(ar_model_name: model_name, action_name: action_arr.uniq).delete_all
      end

      CmPermission.upsert_all(changes, unique_by: :index_cm_permissions_on_model_action_role, record_timestamps: true) if changes.present?

      # `upsert_all` / `delete_all` bypass the association callbacks. The
      # Postgres trigger bumps `permissions_version`; `touch` keeps the
      # fallback cache key (`updated_at`) correct for apps that have not run
      # the trigger migration yet. Reload so this object is not stale.
      touch if changes.present? || deleted.present?
      reload
    end
  end

  private

  def add_permission_change(changes, model_name, action_name, scope_name)
    changes[[model_name, action_name]] ||= {
      cm_role_id: id,
      ar_model_name: model_name,
      action_name:,
      scope_name:
    }
  end

  def valid_default_redirect_path
    return if default_redirect_path.blank?

    # `db:setup` and `db:prepare` run seeds internally, so `db_task_running?`
    # is true for the whole process (top_level_tasks is ['db:setup'], not
    # ['db:seed']). That skips `cm_admin` model registration, leaving
    # `cm_admin_models` empty, so the per-model admin routes in
    # `config/routes.rb` are never drawn. `recognize_path` would then fail on
    # the default `default_redirect_path` (e.g. '/cm_admin/users') and break
    # the seed. Standalone `db:seed` is unaffected — `db_task_running?`
    # explicitly excludes 'db:seed', so models and routes load normally.
    return if ActiveRecord::Base.db_task_running?

    begin
      Rails.application.routes.recognize_path(default_redirect_path)
    rescue ActionController::RoutingError
      errors.add(:default_redirect_path, "should be valid rails path")
    end
  end
end
