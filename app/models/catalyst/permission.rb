class Catalyst::Permission < ApplicationRecord
  self.table_name = "ct_permissions"
  attribute :ar_model_name, Catalyst::Upgrade::LegacyNames::Type.new
  belongs_to :ct_role, touch: true, class_name: "Catalyst::Role", foreign_key: :ct_role_id

  after_save :sync_hidden_permission
  after_destroy :destroy_hidden_permission

  validates :action_name, presence: true, uniqueness: {scope: %i[ar_model_name ct_role_id]}

  def declared_scope?
    return true if scope_name.blank? || scope_name == "all"

    model = Catalyst::Model.find_by(name: ar_model_name)
    action = model&.find_action(action_name)
    action.present? && model.permission_scope_options(action).any? { |_label, declared_name| declared_name.to_s == scope_name }
  end

  def sync_hidden_permission
    companion_action_name = {"new" => "create", "edit" => "update"}[action_name]
    return unless companion_action_name

    companion = Catalyst::Permission.where(action_name: companion_action_name, ar_model_name:, ct_role_id:)
      .first_or_initialize
    companion.scope_name = scope_name
    companion.save! if companion.new_record? || companion.changed?
  end

  def destroy_hidden_permission
    if action_name == "new"
      Catalyst::Permission.where(action_name: "create", ar_model_name:, ct_role_id:).first&.destroy
    elsif action_name == "edit"
      Catalyst::Permission.where(action_name: "update", ar_model_name:, ct_role_id:).first&.destroy
    end
  end
end
