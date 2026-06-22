class CmEmailLog < ApplicationRecord
  include CmAdmin::CmEmailLog

  enum :status, %i[processing success failed]
  enum :triggered_by_type, { user: 'user', system: 'system', scheduled_job: 'scheduled_job' }

  serialize :to, coder: JSON
  serialize :cc, coder: JSON
  serialize :bcc, coder: JSON

  belongs_to :triggered_by, class_name: 'User', optional: true, foreign_key: :triggered_by_id

  scope :search_across, lambda { |query|
    where(
      'message_id ILIKE :q OR subject ILIKE :q OR record_id::text ILIKE :q OR failure_reason ILIKE :q',
      q: "%#{query}%"
    )
  }

  def record_display
    record_url.present? ? "#{module_name} ##{record_id}" : '-'
  end

  def to
    super.is_a?(Array) ? super.join(', ') : super
  end

  def all_recipients
    recipients = []
    Array(to).each { |r| recipients << { email: r['email'], recipient_type: 'to', status: r['status'] } }
    Array(cc).each { |r| recipients << { email: r['email'], recipient_type: 'cc', status: r['status'] } }
    Array(bcc).each { |r| recipients << { email: r['email'], recipient_type: 'bcc', status: r['status'] } }
    recipients
  end

  def recipients
    all_recipients.map { |r| OpenStruct.new(r) }
  end
end
