class Catalyst::Role < ApplicationRecord
  self.table_name = "ct_roles"

  include Catalyst::Admin::Role
  include Trackable

  CATALYST_AI_MODELS = %w[Catalyst::BotConversation Catalyst::BotMessage].freeze
  # Not offered on the role page: create and update are saved along with new and edit.
  UNGRANTABLE_ACTIONS = %w[custom_action_modal custom_action create update].freeze

  has_many :ct_permissions, dependent: :destroy, class_name: "Catalyst::Permission", foreign_key: :ct_role_id
  has_many :users, dependent: :nullify, class_name: Catalyst.config.user_class.to_s, foreign_key: :ct_role_id
  has_and_belongs_to_many :ct_user_groups, class_name: "Catalyst::UserGroup", join_table: "ct_roles_user_groups",
    foreign_key: :ct_role_id, association_foreign_key: :ct_user_group_id

  validates :name, uniqueness: true, presence: true
  validate :valid_default_redirect_path

  after_save :remove_catalyst_ai_permissions, if: :catalyst_ai_just_disabled?

  has_paper_trail

  # Only adds missing permissions and never changes an existing scope, so it is safe to run on every db:seed.
  def self.grant_admin_access!
    Catalyst.register_models!

    transaction do
      find_or_create_by!(name: "Admin").tap do |role|
        Catalyst.config.included_models.each do |model|
          ct_model = Catalyst::Model.find_by(name: model.to_s)
          role.grant_missing_permissions(ct_model) if ct_model
        end
      end
    end
  end

  def grant_missing_permissions(ct_model)
    granted = ct_permissions.where(ar_model_name: ct_model.name).pluck(:action_name, :scope_name).to_h
    missing = ct_model.available_actions.map(&:name).uniq - UNGRANTABLE_ACTIONS - granted.keys

    missing.each do |action_name|
      # Saving new or edit copies its scope to create or update, which may already have a narrower one.
      scope_name = granted.fetch(Catalyst::Permission::COMPANION_ACTIONS[action_name], "all")
      ct_permissions.create!(ar_model_name: ct_model.name, action_name:, scope_name:)
    end
  end

  def update_permissions(permission_params)
    saved = {}
    ct_permissions.group_by(&:ar_model_name).each do |model_name, permissions|
      saved[model_name] ||= {}
      permissions.each do |permission|
        saved[model_name][permission.action_name] = permission.scope_name
      end
    end

    changes = []
    deleted = {}
    permission_params.each do |model_name, action_arr|
      action_arr.each do |action_name, selected_option|
        permission_selected = selected_option.key?("is_checked")
        scope_name = selected_option["scope_name"]

        next if saved[model_name].nil? && !permission_selected

        # new model introduced or previously unselected permission or scope change and the permission is selected
        if (saved[model_name].nil? || saved[model_name][action_name].nil? || saved[model_name][action_name] != scope_name) && permission_selected
          changes << {ct_role_id: id, ar_model_name: model_name, action_name:, scope_name:}
          if action_name == "new"
            changes << {ct_role_id: id, ar_model_name: model_name, action_name: "create", scope_name:}
          elsif action_name == "edit"
            changes << {ct_role_id: id, ar_model_name: model_name, action_name: "update", scope_name:}
          end
        elsif !permission_selected # unselected permission, delete regardless
          deleted[model_name] ||= []
          deleted[model_name] << action_name
          if action_name == "new"
            deleted[model_name] << "create"
          elsif action_name == "edit"
            deleted[model_name] << "update"
          end
        end
      end
    end

    return false unless declared_scopes?(changes)

    deleted.each do |model_name, action_arr|
      ct_permissions.where(ar_model_name: model_name, action_name: action_arr).delete_all
    end

    Catalyst::Permission.upsert_all(changes, unique_by: :index_ct_permissions_on_model_action_role, record_timestamps: true) if changes.present?
  end

  def catalyst_ai_enabled?
    is_catalyst_ai_enabled
  end

  def self.sidekiq_helper_text
    link = ActionController::Base.helpers.link_to("Sidekiq dashboard", "#{::Catalyst::Engine.mount_path}/sidekiq",
      target: "_blank", rel: "noopener")
    ActionController::Base.helpers.safe_join(["Lets users with this role view and manage background jobs in the ", link])
  end

  private

  def declared_scopes?(permissions)
    return true if ActiveRecord::Base.db_task_running?

    undeclared = permissions.reject { |attributes| Catalyst::Permission.new(attributes).declared_scope? }
    undeclared.each do |permission|
      errors.add(:base, "#{permission[:scope_name]} is not a scope of #{permission[:ar_model_name]}##{permission[:action_name]}")
    end
    undeclared.empty?
  end

  def catalyst_ai_just_disabled?
    saved_change_to_is_catalyst_ai_enabled? && !is_catalyst_ai_enabled
  end

  def remove_catalyst_ai_permissions
    ct_permissions.where(ar_model_name: CATALYST_AI_MODELS).delete_all
  end

  def valid_default_redirect_path
    return if default_redirect_path.blank?

    # `db:setup` and `db:prepare` run seeds internally, so `db_task_running?`
    # is true for the whole process (top_level_tasks is ['db:setup'], not
    # ['db:seed']). That skips `catalyst` model registration, leaving
    # `catalyst_models` empty, so the per-model admin routes in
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
