class Catalyst::Permission < ApplicationRecord
  self.table_name = "ct_permissions"
  attribute :ar_model_name, Catalyst::Upgrade::LegacyNames::Type.new
  belongs_to :ct_role, touch: true, class_name: "Catalyst::Role", foreign_key: :ct_role_id

  COMPANION_ACTIONS = {"new" => "create", "edit" => "update"}.freeze

  after_save :sync_hidden_permission
  after_destroy :destroy_hidden_permission

  validates :action_name, presence: true, uniqueness: {scope: %i[ar_model_name ct_role_id]}

  # The only definition of a valid scope: the role page, the importer and Catalyst::Authorization all use it.
  def declared_scope?
    scopes = declared_scopes
    scopes.present? && (scope_name.blank? || scopes.include?(scope_name))
  end

  # nil when the model or the action doesn't exist.
  def declared_scopes
    return ["all"] if email_notifications?

    model = Catalyst::Model.find_by(name: ar_model_name)
    # A model can declare new or edit without its create or update companion, which is stored with the same scope.
    action = model&.find_action(action_name) || model&.find_action(COMPANION_ACTIONS.key(action_name))
    action && (model.permission_scope_options(action).map { |_label, declared_name| declared_name.to_s } | ["all"])
  end

  def sync_hidden_permission
    companion_action_name = COMPANION_ACTIONS[action_name]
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

  private

  # Granted from the role page, but not an action of the model.
  def email_notifications?
    ar_model_name == "Catalyst::EmailLog" && action_name == "receive_email_notifications"
  end
end
