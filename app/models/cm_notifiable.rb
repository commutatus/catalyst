class CmNotifiable < ApplicationRecord
  belongs_to :notifiable, polymorphic: true

  enum :notification_type, %i[email_notification webhook_notification]

  validates :value, presence: true
  validates :notification_type, presence: true

  validate :validate_value_format

  private

  def validate_value_format
    case notification_type
    when 'email_notification'
      errors.add(:value, 'must be a valid email address') unless value.match?(URI::MailTo::EMAIL_REGEXP)
    when 'webhook_notification'
      errors.add(:value, 'must be a valid URL starting with http:// or https://') unless valid_webhook_url?
    end
  end

  def valid_webhook_url?
    return true if slack_webhook_url?

    uri = URI.parse(value)
    uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
  rescue URI::InvalidURIError
    false
  end

  def slack_webhook_url?
    value.match?(%r{\Ahttps://hooks\.slack\.com/services/[A-Z0-9]+/[A-Z0-9]+/[A-Za-z0-9]+\z})
  end
end
