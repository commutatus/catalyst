class CmPermission < ApplicationRecord
  belongs_to :cm_role, touch: true

  after_create :create_hidden_permission
  after_destroy :destroy_hidden_permission

  validates :action_name, presence: true, uniqueness: {scope: %i[ar_model_name cm_role_id]}
  validate :scope_name_must_be_allowed

  class << self
    # Actions which are not record-scoped and therefore do not need a scope.
    UNSCOPED_ACTIONS = %w[create update].freeze

    def scope_allowed?(ar_model_name, action_name, scope_name)
      action = action_name.to_s
      name = scope_name.to_s.strip

      return true if name.blank? && UNSCOPED_ACTIONS.include?(action)
      return false if name.blank?

      model = CmAdmin::Model.find_by(name: ar_model_name.to_s)
      CmAdmin::PermissionScopes.allowed?(name, model:, action_name: action)
    end

    # Bulk writers (`insert_all`, `upsert_all`, raw SQL) skip model
    # validations, so they must validate the whole batch explicitly.
    def validate_scopes!(attributes_list)
      attributes_list.each do |attributes|
        ar_model_name = attributes[:ar_model_name] || attributes["ar_model_name"]
        action_name = attributes[:action_name] || attributes["action_name"]
        scope_name = attributes[:scope_name] || attributes["scope_name"]

        next if scope_allowed?(ar_model_name, action_name, scope_name)

        record = new(ar_model_name:, action_name:, scope_name:)
        record.errors.add(:scope_name, "is not an allowed scope for #{ar_model_name}##{action_name}")
        raise ActiveRecord::RecordInvalid, record
      end
    end
  end

  def create_hidden_permission
    if action_name == "new"
      CmPermission.where(action_name: "create", ar_model_name:, cm_role_id:).first_or_create
    elsif action_name == "edit"
      CmPermission.where(action_name: "update", ar_model_name:, cm_role_id:).first_or_create
    end
  end

  def destroy_hidden_permission
    if action_name == "new"
      CmPermission.where(action_name: "create", ar_model_name:, cm_role_id:).first&.destroy
    elsif action_name == "edit"
      CmPermission.where(action_name: "update", ar_model_name:, cm_role_id:).first&.destroy
    end
  end

  private

  def scope_name_must_be_allowed
    return if self.class.scope_allowed?(ar_model_name, action_name, scope_name)

    errors.add(:scope_name, "is not an allowed scope for #{ar_model_name}##{action_name}")
  end
end
