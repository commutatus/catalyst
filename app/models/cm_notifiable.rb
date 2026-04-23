class CmNotifiable < ApplicationRecord
  belongs_to :notifiable, polymorphic: true

  enum :notification_type, %i[email webhook_url]

  validates :value, presence: true
  validates :notification_type, presence: true

  validate :validate_value_format

  private

  def validate_value_format
    case notification_type
    when 'email'
      errors.add(:value, 'must be a valid email address') unless value.match?(URI::MailTo::EMAIL_REGEXP)
    when 'webhook_url'
      errors.add(:value, 'must be a valid URL starting with http:// or https://') unless value.match?(%r{\Ahttps?://})
    end
  end
end
