# frozen_string_literal: true

class PostmarkWebhookService
  class << self
    def process(payload)
      message_id = payload['MessageID']
      record_type = payload['RecordType']
      return unless message_id.present? && record_type.present?

      email_log = CmEmailLog.find_by(message_id: message_id)
      return unless email_log

      recipient_email = payload['Recipient'] || payload['Email']
      return unless recipient_email.present?

      case record_type
      when 'Delivery'
        email_log.update_recipient_delivery_status(
          email: recipient_email,
          new_status: 'delivered',
          timestamp_field: 'delivered_at',
          timestamp_value: payload['DeliveredAt']
        )
      when 'Open'
        email_log.update_recipient_delivery_status(
          email: recipient_email,
          new_status: 'opened',
          timestamp_field: 'last_opened_at',
          timestamp_value: payload['ReceivedAt'],
          first_opened_at: payload['FirstOpen'] == true ? payload['ReceivedAt'] : nil
        )
      when 'Click'
        email_log.update_recipient_delivery_status(
          email: recipient_email,
          new_status: 'clicked'
        )
      when 'Bounce'
        handle_bounce(email_log, payload, recipient_email)
      end
    end

    private

    def handle_bounce(email_log, payload, recipient_email)
      status = case payload['Type']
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
        timestamp_value: payload['BouncedAt']
      )
    end
  end
end
