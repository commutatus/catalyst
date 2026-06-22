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
    return super unless super.is_a?(Array)

    super.map { |r| r.is_a?(Hash) ? r['email'] : r }.join(', ')
  end

  def all_recipients
    recipients = []
    Array(read_attribute(:to)).each { |r| recipients << recipient_entry(r, 'to') }
    Array(read_attribute(:cc)).each { |r| recipients << recipient_entry(r, 'cc') }
    Array(read_attribute(:bcc)).each { |r| recipients << recipient_entry(r, 'bcc') }
    recipients
  end

  def recipients
    all_recipients.map { |r| OpenStruct.new(r) }
  end

  private

  def recipient_entry(r, type)
    if r.is_a?(Hash)
      { email: r['email'], recipient_type: type, status: r['status'] }
    else
      { email: r, recipient_type: type, status: nil }
    end
  end
end
