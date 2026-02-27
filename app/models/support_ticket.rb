class SupportTicket < ApplicationRecord
  include CmAdmin::SupportTicket

  belongs_to :created_by, class_name: 'User', foreign_key: 'created_by_id'
  belongs_to :cm_admin_installation, optional: true

  has_rich_text :description

  has_many_attached :attachments

  validates :name, presence: true
  validates :description, presence: true

  before_validation :set_defaults

  private

  def set_defaults
    self.created_by_id ||= Current.user.id
    self.created_by_name ||= Current.user&.cm_display_name || Current.user&.name
  end
end
