class Catalyst::Notifiable < ApplicationRecord
  self.table_name = "ct_notifiables"

  belongs_to :notifiable, polymorphic: true

  enum :notification_type, %i[email slack_webhook]

  validates :value, presence: true
  validates :notification_type, presence: true

  validate :validate_value_format

  private

  def validate_value_format
    case notification_type
    when "email"
      errors.add(:value, "must be a valid email address") unless value.to_s.match?(URI::MailTo::EMAIL_REGEXP)
    when "slack_webhook"
      errors.add(:value, "must be a valid Slack webhook URL (https://hooks.slack.com/services/...)") unless SlackService.webhook_url?(value)
    end
  end
end
