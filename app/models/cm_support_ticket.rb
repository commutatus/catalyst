class CmSupportTicket < ApplicationRecord
  include CmAdmin::CmSupportTicket
  include BridgeSync

  belongs_to :created_by, class_name: 'User', foreign_key: 'created_by_id', optional: true

  delegate :project_name, to: :cm_admin_installation, prefix: true, allow_nil: true

  has_rich_text :description

  has_many_attached :attachments
  has_many :comments, as: :commentable, dependent: :destroy, class_name: 'CmComment'

  validates :name, presence: true
  validates :description, presence: true

  before_validation :set_defaults

  def cm_admin_installation
    return nil unless defined?(CmAdminInstallation)

    CmAdminInstallation.find_by(id: cm_admin_installation_id)
  end

  private

  def set_defaults
    return if self.class.bridge_platform?

    self.created_by_id ||= Current.user&.id
    self.created_by_name ||= Current.user&.cm_display_name || Current.user&.name
    self.created_by_email ||= Current.user&.email
  end
end
