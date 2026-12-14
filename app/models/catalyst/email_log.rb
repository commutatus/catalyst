class Catalyst::EmailLog < ApplicationRecord
  self.table_name = "ct_email_logs"

  Recipient = Struct.new(:email, :recipient_type, :status, :processed_at, :delivered_at, :first_opened_at, :last_opened_at, :failed_at)
  RecipientEngagement = Struct.new(:email, :recipient_type, :status, :processed_at, :delivered_at,
    :first_opened_at, :last_opened_at, :failed_at,
    :total_opens, :link_clicks)
  ClickDetailRow = Struct.new(:link, :link_clicks, :click_rate)

  enum :status, %i[processing success failed partial_success skipped]
  enum :triggered_by_type, {user: "user", system: "system", scheduled_job: "scheduled_job"}
  enum :email_purpose, {transactional: "transactional", marketing: "marketing"}, default: :transactional

  NEGATIVE_RECIPIENT_STATUSES = %w[failed hard_bounce inactive_recipient undeliverable].freeze
  OPEN_EQUIVALENT_STATUSES = %w[opened clicked].freeze

  RECIPIENT_STATUS_TRANSITIONS = {
    "processing" => %w[processed failed delivered opened clicked hard_bounce inactive_recipient undeliverable],
    "processed" => %w[delivered opened clicked hard_bounce inactive_recipient undeliverable],
    "delivered" => %w[opened clicked],
    "opened" => %w[clicked],
    "clicked" => [],
    "failed" => [],
    "hard_bounce" => [],
    "inactive_recipient" => [],
    "undeliverable" => [],
    "unsubscribed" => []
  }.freeze

  include Catalyst::Admin::EmailLog

  serialize :to, coder: JSON
  serialize :cc, coder: JSON
  serialize :bcc, coder: JSON

  belongs_to :triggered_by, class_name: Catalyst.config.user_class.to_s, optional: true,
    foreign_key: :triggered_by_id
  belongs_to :record, polymorphic: true, optional: true
  has_many :ct_webhook_events, -> { order(created_at: :desc) }, as: :eventable, class_name: "Catalyst::WebhookEvent"

  after_update :sync_omni_message_status, if: -> { saved_change_to_status? && Catalyst.config.omni_channel.enabled }

  scope :search_across, lambda { |query|
    where(
      "id::text ILIKE :q OR message_id ILIKE :q OR subject ILIKE :q OR record_id::text ILIKE :q OR failure_reason ILIKE :q",
      q: "%#{query}%"
    )
  }

  scope :filter_by_to_email, lambda { |emails, _condition = nil|
    return all if emails.blank?

    emails = Array(emails)
    where(
      emails.map { '"to"::text ILIKE ?' }.join(" OR "),
      *emails.map { |email| "%#{sanitize_sql_like(email)}%" }
    )
  }

  def message_id_display
    return "-" if message_id.blank? || message_id.starts_with?("#{Catalyst::Engine.mount_path}/ct_email_logs/")

    message_id
  end

  def ct_display_name
    "[#{id}] #{subject}"
  end

  def purpose_display
    return "-" if email_purpose.blank?
    return email_purpose unless Catalyst::EmailUnsubscription.unsubscribable_purpose?(email_purpose)

    Catalyst::EmailUnsubscription.purpose_label(email_purpose)
  end

  def triggered_by_type_display
    triggered_by_type&.titleize
  end

  def to
    return super unless super.is_a?(Array)

    super.map { |recipient| recipient.is_a?(Hash) ? recipient["email"] : recipient }.join(", ")
  end

  def all_recipients
    Array(read_attribute(:to)).map { |recipient| recipient_entry(recipient, "TO") } +
      Array(read_attribute(:cc)).map { |recipient| recipient_entry(recipient, "CC") } +
      Array(read_attribute(:bcc)).map { |recipient| recipient_entry(recipient, "BCC") }
  end

  def recipients
    all_recipients.map { |recipient| Recipient.new(**recipient) }
  end

  def recipients_with_engagement
    events = ct_webhook_events.includes(:recipient).to_a
    events_by_email = events.group_by { |event| event.recipient&.email&.to_s&.downcase.presence || event.recipient_email }
    recipients.map do |recipient|
      matched = events_by_email.fetch(recipient.email.to_s.downcase, [])
      self.class.engagement_for(recipient,
        matched.select { |event| event.event_type == "Open" },
        matched.select { |event| event.event_type == "Click" })
    end
  end

  def self.engagement_for(recipient, opens, clicks)
    first_opened_at = recipient.first_opened_at
    unless first_opened_at.present?
      first_open_event = opens.find { |event| event.payload["FirstOpen"] == true }
      first_opened_at = first_open_event && first_open_event.payload["ReceivedAt"]
    end
    RecipientEngagement.new(
      email: recipient.email,
      recipient_type: recipient.recipient_type,
      status: recipient.status,
      processed_at: recipient.processed_at,
      delivered_at: recipient.delivered_at,
      first_opened_at: first_opened_at,
      last_opened_at: recipient.last_opened_at,
      failed_at: recipient.failed_at,
      total_opens: opens.size,
      link_clicks: clicks.size
    )
  end

  def self.format_percentage(numerator, denominator)
    return "0%" if denominator.zero?

    percentage = (numerator * 100.0 / denominator).round(2)
    display = if percentage.zero?
      numerator.positive? ? "<0.01" : "0"
    else
      percentage.to_s.sub(/\.0+\z/, "")
    end
    "#{display}%"
  end

  def self.click_details_from_events(events, total_recipients)
    rows = events.group_by { |event| event.original_link.presence || event.payload["OriginalLink"].presence }.filter_map do |link, link_events|
      next if link.blank?

      clicks = link_events.size
      ClickDetailRow.new(link: link, link_clicks: clicks, click_rate: format_percentage(clicks, total_recipients))
    end
    rows.sort_by { |row| [-row.link_clicks, row.link] }
  end

  def click_details
    self.class.click_details_from_events(
      ct_webhook_events.where(event_type: "Click").to_a, all_recipients.size
    )
  end

  def update_recipient_delivery_status(email:, new_status:, timestamp_field: nil, timestamp_value: nil,
    first_opened_at: nil)
    transitioned = false

    with_lock do
      updates = {}

      %i[to cc bcc].each do |column|
        recipients = Array(read_attribute(column))
        next if recipients.blank?

        updated = recipients.map do |recipient|
          next recipient unless recipient.is_a?(Hash) && recipient["email"].to_s.downcase == email.to_s.downcase

          if timestamp_field.present?
            if timestamp_field == "last_opened_at"
              recipient[timestamp_field] = timestamp_value
            else
              recipient[timestamp_field] ||= timestamp_value
            end
          end

          recipient["first_opened_at"] ||= first_opened_at if first_opened_at.present?

          if can_transition_recipient_status?(recipient["status"], new_status)
            transitioned = true
            recipient["status"] = new_status
          end
          recipient
        end

        updates[column] = updated
      end

      updates[:status] = calculate_overall_status
      update!(updates)
    end

    after_recipient_status_update(email:, new_status:) if transitioned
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

  def sync_omni_message_status
    Catalyst::Message.where(ct_email_log_id: id).find_each do |message|
      Catalyst::OmniChannel::SyncEmailStatus.sync!(message, self)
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
        email: recipient_data["email"],
        recipient_type: type,
        status: recipient_data["status"],
        processed_at: recipient_data["processed_at"],
        delivered_at: recipient_data["delivered_at"],
        first_opened_at: recipient_data["first_opened_at"],
        last_opened_at: recipient_data["last_opened_at"],
        failed_at: recipient_data["failed_at"]
      }
    else
      {email: recipient_data, recipient_type: type, status: nil, processed_at: nil, delivered_at: nil, first_opened_at: nil, last_opened_at: nil,
       failed_at: nil}
    end
  end

  include Catalyst::Customisation::EmailLog
end
