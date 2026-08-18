class ProcessPostmarkWebhookJob < ApplicationJob
  def perform(event)
    message_id = event['MessageID']
    record_type = event['RecordType']
    return unless message_id.present? && record_type.present?

    email_log = CmEmailLog.find_by(message_id: message_id)
    return unless email_log

    recipient_email = event['Recipient'] || event['Email']
    return unless recipient_email.present?

    case record_type
    when 'Delivery'
      email_log.update_recipient_delivery_status(
        email: recipient_email,
        new_status: 'delivered',
        timestamp_field: 'delivered_at',
        timestamp_value: event['DeliveredAt']
      )
    when 'Open'
      email_log.update_recipient_delivery_status(
        email: recipient_email,
        new_status: 'opened',
        timestamp_field: 'last_opened_at',
        timestamp_value: event['ReceivedAt'] || event['OpenedAt']
      )
    when 'Bounce'
      handle_bounce(email_log, event, recipient_email)
    end
  end

  private

  def handle_bounce(email_log, event, recipient_email)
    status = case event['Type']
             when 'HardBounce' then 'hard_bounce'
             when 'Transient', 'DnsError', 'SpamNotification' then 'undeliverable'
             when 'Unsubscribe' then 'inactive_recipient'
             else
               return
             end

    email_log.update_recipient_delivery_status(
      email: recipient_email,
      new_status: status,
      timestamp_field: 'failed_at',
      timestamp_value: event['BouncedAt']
    )
  end
end
