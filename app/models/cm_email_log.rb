class CmEmailLog < ApplicationRecord
  Recipient = Struct.new(:email, :recipient_type, :status, keyword_init: true)

  enum :status, %i[processing success failed]
  enum :triggered_by_type, { user: 'user', system: 'system', scheduled_job: 'scheduled_job' }

  include CmAdmin::CmEmailLog

  serialize :to, coder: JSON
  serialize :cc, coder: JSON
  serialize :bcc, coder: JSON

  belongs_to :triggered_by, class_name: 'User', optional: true, foreign_key: :triggered_by_id
  belongs_to :record, polymorphic: true, optional: true

  scope :search_across, lambda { |query|
    where(
      'id::text ILIKE :q OR message_id ILIKE :q OR subject ILIKE :q OR record_id::text ILIKE :q OR failure_reason ILIKE :q',
      q: "%#{query}%"
    )
  }

  scope :filter_by_to_email, lambda { |emails|
    return all if emails.blank?

    emails = Array(emails)
    where(
      emails.map { '"to"::text ILIKE ?' }.join(' OR '),
      *emails.map { |email| "%#{sanitize_sql_like(email)}%" }
    )
  }

  def record_display
    record_url.present? ? "#{module_name} ##{record_id}" : '-'
  end

  def message_id_display
    return '-' if message_id.blank? || message_id.starts_with?('/cm_admin/cm_email_logs/')

    message_id
  end

  def triggered_by_type_display
    triggered_by_type&.titleize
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
    all_recipients.map { |r| Recipient.new(**r) }
  end

  private

  def recipient_entry(recipient_data, type)
    if recipient_data.is_a?(Hash)
      { email: recipient_data['email'], recipient_type: type, status: recipient_data['status'] }
    else
      { email: recipient_data, recipient_type: type, status: nil }
    end
  end
end
