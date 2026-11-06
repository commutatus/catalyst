class CmPermission < ApplicationRecord
  belongs_to :cm_role, touch: true

  after_save :sync_hidden_permission
  after_destroy :destroy_hidden_permission

  validates :action_name, presence: true, uniqueness: {scope: %i[ar_model_name cm_role_id]}

  def sync_hidden_permission
    companion_action_name = {"new" => "create", "edit" => "update"}[action_name]
    return unless companion_action_name

    companion = CmPermission.where(action_name: companion_action_name, ar_model_name:, cm_role_id:)
      .first_or_initialize
    companion.scope_name = scope_name
    companion.save! if companion.new_record? || companion.changed?
  end

  def destroy_hidden_permission
    if action_name == "new"
      CmPermission.where(action_name: "create", ar_model_name:, cm_role_id:).first&.destroy
    elsif action_name == "edit"
      CmPermission.where(action_name: "update", ar_model_name:, cm_role_id:).first&.destroy
    end
  end
end
