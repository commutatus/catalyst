# Records that one user has read or dismissed a CmNotification, as a notification can go to many users.
class CmNotificationReceipt < ApplicationRecord
  belongs_to :cm_notification
  belongs_to :user, class_name: CmAdmin.config.user_class.to_s

  validates :user_id, uniqueness: {scope: :cm_notification_id}
end
