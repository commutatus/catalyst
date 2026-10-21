class CmEmailLog < ApplicationRecord
  Recipient = Struct.new(:email, :recipient_type, :status, :processed_at, :delivered_at, :last_opened_at, :failed_at, keyword_init: true)

  enum :status, %i[processing success failed partial_success]
  enum :triggered_by_type, { user: 'user', system: 'system', scheduled_job: 'scheduled_job' }

  NEGATIVE_RECIPIENT_STATUSES = %w[failed hard_bounce inactive_recipient undeliverable].freeze

  RECIPIENT_STATUS_TRANSITIONS = {
    'processing' => %w[processed failed delivered opened hard_bounce inactive_recipient undeliverable],
    'processed' => %w[delivered opened hard_bounce inactive_recipient undeliverable],
    'delivered' => %w[opened],
    'opened' => [],
    'failed' => [],
    'hard_bounce' => [],
    'inactive_recipient' => [],
    'undeliverable' => []
  }.freeze

  include CmAdmin::CmEmailLog

  serialize :to, coder: JSON
  serialize :cc, coder: JSON
  serialize :bcc, coder: JSON

  belongs_to :triggered_by, class_name: CmAdmin.config.user_class.to_s, optional: true,
                            foreign_key: :triggered_by_id
  belongs_to :record, polymorphic: true, optional: true

  scope :search_across, lambda { |query|
    where(
      'id::text ILIKE :q OR message_id ILIKE :q OR subject ILIKE :q OR record_id::text ILIKE :q OR failure_reason ILIKE :q',
      q: "%#{query}%"
    )
  }

  scope :filter_by_to_email, lambda { |emails, _condition = nil|
    return all if emails.blank?

    emails = Array(emails)
    where(
      emails.map { '"to"::text ILIKE ?' }.join(' OR '),
      *emails.map { |email| "%#{sanitize_sql_like(email)}%" }
    )
  }

  def message_id_display
    return '-' if message_id.blank? || message_id.starts_with?('/cm_admin/cm_email_logs/')

    message_id
  end

  def cm_display_name
    "[#{id}] #{subject}"
  end

  def triggered_by_type_display
    triggered_by_type&.titleize
  end

  def to
    return super unless super.is_a?(Array)

    super.map { |recipient| recipient.is_a?(Hash) ? recipient['email'] : recipient }.join(', ')
  end

  def all_recipients
    Array(read_attribute(:to)).map { |recipient| recipient_entry(recipient, 'TO') } +
      Array(read_attribute(:cc)).map { |recipient| recipient_entry(recipient, 'CC') } +
      Array(read_attribute(:bcc)).map { |recipient| recipient_entry(recipient, 'BCC') }
  end

  def recipients
    all_recipients.map { |recipient| Recipient.new(**recipient) }
  end

  def update_recipient_delivery_status(email:, new_status:, timestamp_field:, timestamp_value:)
    with_lock do
      updates = {}

      %i[to cc bcc].each do |column|
        recipients = Array(read_attribute(column))
        next if recipients.blank?

        updated = recipients.map do |recipient|
          next recipient unless recipient.is_a?(Hash) && recipient['email'].to_s.downcase == email.to_s.downcase

          if timestamp_field.present?
            recipient[timestamp_field] = timestamp_value if timestamp_field == 'last_opened_at'
            recipient[timestamp_field] ||= timestamp_value if timestamp_field != 'last_opened_at'
          end

          if can_transition_recipient_status?(recipient['status'], new_status)
            recipient['status'] = new_status
          end
          recipient
        end

        updates[column] = updated
      end

      updates[:status] = calculate_overall_status
      update!(updates)
    end
  end

  def calculate_overall_status
    statuses = recipients.map(&:status)

    return :processing if statuses.any?(&:blank?)

    negative_count = statuses.count { |s| NEGATIVE_RECIPIENT_STATUSES.include?(s) }

    if negative_count == statuses.size
      :failed
    elsif negative_count.positive?
      :partial_success
    else
      :success
    end
  end

  private

  def can_transition_recipient_status?(current_status, new_status)
    return true if current_status.blank?

    RECIPIENT_STATUS_TRANSITIONS.fetch(current_status, []).include?(new_status)
  end

  def recipient_entry(recipient_data, type)
    if recipient_data.is_a?(Hash)
      {
        email: recipient_data['email'],
        recipient_type: type,
        status: recipient_data['status'],
        processed_at: recipient_data['processed_at'],
        delivered_at: recipient_data['delivered_at'],
        last_opened_at: recipient_data['last_opened_at'],
        failed_at: recipient_data['failed_at']
      }
    else
      { email: recipient_data, recipient_type: type, status: nil, processed_at: nil, delivered_at: nil, last_opened_at: nil, failed_at: nil }
    end
  end
end
