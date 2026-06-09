class CmEmailJob < ApplicationRecord
  include CmAdmin::CmEmailJob

  enum :status, %i[processing success failed]
  enum :triggered_by_type, { user: 'user', system: 'system', scheduled_job: 'scheduled_job' }

  serialize :to, coder: JSON
  serialize :cc, coder: JSON
  serialize :bcc, coder: JSON

  belongs_to :triggered_by, class_name: 'User', optional: true, foreign_key: :triggered_by_id

  before_create :assign_message_id

  scope :search_across, lambda { |query|
    where(
      'message_id ILIKE :q OR subject ILIKE :q OR record_id::text ILIKE :q OR failure_reason ILIKE :q',
      q: "%#{query}%"
    )
  }

  def record_display
    record_url.present? ? "#{module_name} ##{record_id}" : '-'
  end

  private

  def assign_message_id
    self.message_id ||= "<#{SecureRandom.uuid}@cm-admin>"
  end
end
