require "resolv"

class Catalyst::SendEmailJob < ApplicationJob
  retry_on StandardError, attempts: 0

  POSTMARK_ERRORS = {
    Postmark::InactiveRecipientError =>
      "Recipient email address is inactive or has bounced. The recipient needs to be reactivated in Postmark or use a different email address.",
    Postmark::ApiInputError =>
      "Invalid email message. Please check that the email has a valid subject and body content.",
    Postmark::Error =>
      ->(e) { "Postmark API error: #{e.message}. Please check your Postmark configuration and try again." }
  }.freeze

  queue_as :default

  def perform(**options)
    if Catalyst::EmailUnsubscription.unsubscribable_purpose?(options[:email_purpose])
      recipients = unique_recipients(options)
      if recipients.size > 1
        recipients.each { |email| self.class.perform_later(**options, to: email, cc: nil, bcc: nil) }
        return
      end
    end

    deliver(**options)
  end

  private

  def unique_recipients(options)
    %i[to cc bcc].flat_map { |key| Array(options[key]) }.map { |email| email.to_s.strip }
      .reject(&:blank?).uniq(&:downcase)
  end

  def deliver(to:, subject:, cc: nil, bcc: nil, reply_to: nil, body: nil, from: nil, from_name: nil,
    template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil,
    button_link: nil, attachments: [], button_background_color: nil, message_id: nil,
    in_reply_to: nil, references: nil, delivery_method_options: {}, email_template_settings: {},
    logo_url: nil, full_width: false, module_name: nil, record_type: nil, record_id: nil,
    record_url: nil, triggered_by_type: "system", triggered_by_id: nil,
    notify_on_failure: true, ct_message_id: nil, email_purpose: :transactional)
    @notify_on_failure = notify_on_failure
    @ct_message_id = ct_message_id
    email_purpose = email_purpose.presence&.to_s || "transactional"
    unsubscribable = Catalyst::EmailUnsubscription.unsubscribable_purpose?(email_purpose)
    if unsubscribable
      to = (Array(to) + Array(cc) + Array(bcc)).first(1)
      cc = nil
      bcc = nil
    end
    to_valid, to_invalid = partition_recipients_by_domain(Catalyst::Utils.normalize_identifiers(to))
    cc_valid, cc_invalid = partition_recipients_by_domain(Catalyst::Utils.normalize_identifiers(cc))
    bcc_valid, bcc_invalid = partition_recipients_by_domain(Catalyst::Utils.normalize_identifiers(bcc))

    to_recipients = recipients_with_status(to_valid, "processing") + recipients_with_status(to_invalid, "failed", "failed_at", Time.current.iso8601)
    cc_recipients = recipients_with_status(cc_valid, "processing") + recipients_with_status(cc_invalid, "failed", "failed_at", Time.current.iso8601)
    bcc_recipients = recipients_with_status(bcc_valid, "processing") + recipients_with_status(bcc_invalid, "failed", "failed_at", Time.current.iso8601)

    email_job = create_email_log(
      to_recipients: to_recipients,
      cc_recipients: cc_recipients,
      bcc_recipients: bcc_recipients,
      reply_to: reply_to,
      from: from,
      from_name: from_name,
      subject: subject,
      template: template,
      partial_file_path: partial_file_path,
      in_reply_to: in_reply_to,
      references: references,
      delivery_method_options: delivery_method_options,
      attachments: attachments,
      module_name: module_name,
      record_type: record_type,
      record_id: record_id,
      record_url: record_url,
      triggered_by_type: triggered_by_type,
      triggered_by_id: triggered_by_id,
      email_purpose: email_purpose
    )
    attach_ct_message_log(email_job)

    if unsubscribable && Catalyst::EmailUnsubscription.unsubscribed_from?(email: to_valid.first || to.first, email_purpose:)
      skip_unsubscribed_recipient(email_job, to_recipients)
      return
    end

    if to_valid.empty?
      handle_email_failure(email_job, "Invalid recipient address", "InvalidRecipientDomainError",
        nil, to_recipients, cc_recipients, bcc_recipients)
      return
    end

    delivered_mail = Catalyst::Mailer.catalyst_email(
      to: to_valid, cc: cc_valid.presence, bcc: bcc_valid.presence, reply_to: reply_to, subject: subject,
      body: body, from: from, from_name: from_name, template: template,
      partial_file_path: partial_file_path, partial_locals: partial_locals,
      button_text: button_text, button_link: button_link, file_attachments: attachments,
      button_background_color: button_background_color, message_id: message_id,
      in_reply_to: in_reply_to, references: references, delivery_method_options: delivery_method_options,
      email_template_settings: email_template_settings, logo_url: logo_url,
      full_width: full_width, email_purpose: email_purpose,
      unsubscribe_url: unsubscribable ? Catalyst::EmailUnsubscription.unsubscribe_url(email: to_valid.first, email_purpose:, email_log_id: email_job&.id) : nil,
      unsubscribe_label: unsubscribable ? Catalyst::EmailUnsubscription.purpose_label(email_purpose) : nil
    ).deliver_now

    postmark_message_id = delivered_mail.postmark_response&.dig("MessageID")
    inactive_emails = extract_inactive_recipients(delivered_mail.postmark_response)
    has_invalid_domain_recipients = (to_invalid + cc_invalid + bcc_invalid).any?
    email_job&.update!(
      status: has_invalid_domain_recipients ? :failed : :processing,
      sent_at: Time.current,
      failure_reason: has_invalid_domain_recipients ? "Invalid recipient address" : nil,
      failed_at: has_invalid_domain_recipients ? Time.current : nil,
      message_id: postmark_message_id,
      to: recipients_with_status(to_recipients, "processed", "processed_at", Time.current.iso8601, inactive_emails),
      cc: recipients_with_status(cc_recipients, "processed", "processed_at", Time.current.iso8601, inactive_emails),
      bcc: recipients_with_status(bcc_recipients, "processed", "processed_at", Time.current.iso8601, inactive_emails)
    )
    link_ct_message(email_job, postmark_message_id)
    return unless has_invalid_domain_recipients && @notify_on_failure && email_job.present?

    begin
      send_failure_notification(email_job)
    rescue => e
      Catalyst.report_error(e)
    end
  rescue Postmark::Error => e
    if email_job
      handle_postmark_error(email_job, e, to_recipients, cc_recipients, bcc_recipients)
    else
      Catalyst.report_error(e)
    end
  rescue => e
    if email_job
      handle_email_failure(email_job, e.message, e.class.name, e, to_recipients, cc_recipients, bcc_recipients)
    else
      Catalyst.report_error(e)
    end
  end

  # Linked before delivery so ReconcileMessagesJob can tell a send that never
  # started (no log) from one that crashed mid-delivery (log without sent_at).
  def attach_ct_message_log(email_log)
    return if @ct_message_id.blank? || email_log.nil?

    Catalyst::Message.where(id: @ct_message_id).update_all(ct_email_log_id: email_log.id)
  rescue => e
    Catalyst.report_error(e, message: "Omni message link failed")
  end

  def link_ct_message(email_log, postmark_message_id, error_code: nil, failure_reason: nil)
    return if @ct_message_id.blank?

    message = Catalyst::Message.find_by(id: @ct_message_id)
    return unless message

    message.update!(ct_email_log_id: email_log&.id, provider_message_id: postmark_message_id)
    if email_log
      Catalyst::OmniChannel::SyncEmailStatus.sync!(message, email_log)
    else
      # Email logging is off, so there is no log to sync from.
      Catalyst::OmniChannel::SyncEmailStatus.apply!(message, error_code ? "failed" : "sent",
        error_code: error_code, failure_reason: failure_reason)
    end
  rescue => e
    Catalyst.report_error(e, message: "Omni message link failed")
  end

  def create_email_log(to_recipients:, cc_recipients:, bcc_recipients:, reply_to:, from:, from_name:,
    subject:, template:, partial_file_path:, in_reply_to:, references:,
    delivery_method_options:, attachments:, module_name:, record_type:, record_id:,
    record_url:, triggered_by_type:, triggered_by_id:, email_purpose:)
    return nil unless Catalyst.config.enable_email_logging

    Catalyst::EmailLog.create(
      to: to_recipients,
      cc: cc_recipients.presence,
      bcc: bcc_recipients.presence,
      reply_to: reply_to,
      from_email: sender_email(from),
      from_name: from_name,
      subject: subject,
      template_name: template&.to_s,
      partial_file_path: partial_file_path,
      in_reply_to: in_reply_to,
      references: references,
      delivery_method_options: delivery_method_options.presence,
      attachment_metadata: attachments.map { |a| {filename: a[:filename]} }.presence,
      module_name: module_name,
      record_type: record_type,
      record_id: record_id,
      record_url: record_url,
      triggered_by_type: triggered_by_type,
      triggered_by_id: triggered_by_id,
      status: :processing,
      email_purpose: email_purpose
    )
  end

  def skip_unsubscribed_recipient(email_job, to_recipients)
    return if email_job.nil?

    email_job.update!(
      status: :skipped,
      failure_reason: "Recipient unsubscribed from #{Catalyst::EmailUnsubscription.purpose_label(email_job.email_purpose)}",
      to: recipients_with_status(to_recipients, "unsubscribed")
    )
  end

  def handle_postmark_error(email_job, error, to_recipients, cc_recipients, bcc_recipients)
    error_class = error.class
    handler = error_class.ancestors.lazy.filter_map { |klass| POSTMARK_ERRORS[klass] }.first
    failure_message = handler.is_a?(Proc) ? handler.call(error) : handler

    handle_email_failure(email_job, failure_message, error_class.name, error, to_recipients, cc_recipients, bcc_recipients)
  end

  def handle_email_failure(email_job, message, error_code, error, to_recipients, cc_recipients, bcc_recipients)
    email_job&.update!(
      status: :failed,
      failure_reason: message&.lines&.first&.strip,
      error_code: error_code,
      raw_error_response: error&.backtrace&.first(10)&.join("\n"),
      failed_at: Time.current,
      to: recipients_with_status(to_recipients, "failed", "failed_at", Time.current.iso8601),
      cc: recipients_with_status(cc_recipients, "failed", "failed_at", Time.current.iso8601),
      bcc: recipients_with_status(bcc_recipients, "failed", "failed_at", Time.current.iso8601)
    )
    link_ct_message(email_job, nil, error_code: error_code, failure_reason: message)
    return unless @notify_on_failure && email_job.present?

    begin
      send_failure_notification(email_job)
    rescue => e
      Catalyst.report_error(e)
    end
  end

  def send_failure_notification(email_job)
    EmailJobNotificationService.new.send_email_job_failure(email_log: email_job)
  end

  def recipients_with_status(recipients, status, timestamp_field = nil, timestamp_value = nil, inactive_emails = nil)
    recipients.map do |recipient|
      next {"email" => recipient, "status" => status} unless recipient.is_a?(Hash)

      if inactive_emails&.include?(recipient["email"].to_s.downcase)
        recipient.merge("status" => "inactive_recipient", "processed_at" => timestamp_value, "failed_at" => Time.current.iso8601)
      elsif recipient["status"] == "failed" && status != "failed"
        recipient
      else
        recipient.merge("status" => status).tap do |r|
          r[timestamp_field] = timestamp_value if timestamp_field.present?
        end
      end
    end
  end

  def extract_inactive_recipients(postmark_response)
    message = postmark_response&.dig("Message").to_s
    return [] unless message.include?("will not deliver to these inactive addresses:")

    inactive_part = message.split("will not deliver to these inactive addresses:").last
    inactive_part.to_s.scan(/[\w.+-]+@[\w.-]+/).map(&:downcase)
  end

  def partition_recipients_by_domain(emails)
    emails.partition do |email|
      domain = email.to_s.split("@").last
      next false if domain.blank?

      begin
        Resolv::DNS.open do |dns|
          dns.timeouts = 3
          mx = dns.getresources(domain, Resolv::DNS::Resource::IN::MX)
          next true if mx.any? { |record| record.exchange.to_s.present? }
          next false if mx.any?

          dns.getresources(domain, Resolv::DNS::Resource::IN::A).any?
        end
      rescue
        true
      end
    end
  end

  def sender_email(from)
    raw = from || Rails.configuration.x.project_settings.default_from_email
    return raw if raw.blank?

    raw.match(/<([^>]+)>/)&.[](1) || raw
  end
end
