# An in-app notification shown to admin users, created through CmAdmin.notify.
# Not related to CmNotifiable, which stores email and Slack destinations for cron job alerts.
class CmNotification < ApplicationRecord
  belongs_to :recipient, polymorphic: true, optional: true
  has_many :receipts, class_name: "CmNotificationReceipt", dependent: :destroy

  enum :level, {info: 0, success: 1, warning: 2, danger: 3}
  enum :display, {toast: 0}

  validates :title, presence: true
  validates :link, format: {with: %r{\A(/|https?://)}, message: "must be a path or an http(s) URL"}, allow_blank: true

  def deliver
    CmAdmin::NotificationChannel.broadcast_notification(self)
  end
end
