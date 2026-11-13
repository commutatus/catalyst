# An in-app notification shown to admin users, created through CmAdmin.notify.
# Not related to CmNotifiable, which stores email and Slack destinations for cron job alerts.
class CmNotification < ApplicationRecord
  # A notification nobody opened the admin for is dropped after this long.
  DEFAULT_TTL = 7.days

  belongs_to :recipient, polymorphic: true, optional: true
  has_many :receipts, class_name: "CmNotificationReceipt", dependent: :destroy

  enum :level, {info: 0, success: 1, warning: 2, danger: 3}
  enum :display, {toast: 0, banner: 1}

  validates :title, presence: true
  validates :link, format: {with: %r{\A(/|https?://)}, message: "must be a path or an http(s) URL"}, allow_blank: true

  before_create { self.expires_at ||= DEFAULT_TTL.from_now }

  # The notifications to show the user on their next page load: addressed to them, not expired and not seen yet.
  def self.pending_for(user)
    where(recipient: [user, user.try(:cm_role)].compact)
      .or(where(recipient: nil))
      .where("expires_at IS NULL OR expires_at > ?", Time.current)
      .where.not(id: CmNotificationReceipt.where(user:).select(:cm_notification_id))
      .order(:created_at)
  end

  # Pushes the notification to the browsers that have the admin open right now.
  def deliver
    CmAdmin::NotificationChannel.broadcast_notification(self)
  end

  def seen_by(user)
    receipts.find_or_create_by!(user:)
  end
end
