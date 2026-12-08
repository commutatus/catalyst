module Catalyst
  module OmniChannel
    # Sweeps outbound messages whose send outcome is unknown or lost:
    # - sending: the provider may or may not have accepted the message, so it
    #   is never resent. Twilio sends are reconciled against the provider by
    #   SID and email sends against their EmailLog; anything still unconfirmed
    #   is marked failed for manual retry.
    # - queued: the provider was never called (the claim never happened), so
    #   re-enqueueing is safe.
    # Schedule with sidekiq-cron (e.g. every 10 minutes) in the host app.
    class ReconcileMessagesJob < ApplicationJob
      queue_as :default

      STALE_AFTER = 15.minutes
      # Email sends hand off to SendEmailJob, which can sit in a backed-up queue
      # long after STALE_AFTER. Failing them early would invite a manual resend
      # while the original is still pending, so only give up after this long.
      EMAIL_GIVE_UP_AFTER = 24.hours
      UNKNOWN_OUTCOME = StatusTransitionGuard::UNKNOWN_OUTCOME_ERROR_CODE

      def perform
        reconcile_uncertain_sends
        requeue_stuck_queued
      end

      private

      def reconcile_uncertain_sends
        Catalyst::Message.outbound.where(status: :sending)
          .where("COALESCE(sending_started_at, updated_at) < ?", STALE_AFTER.ago)
          .includes(:conversation, :ct_email_log).find_each do |message|
          if message.email?
            reconcile_email(message)
          elsif message.twilio? && message.provider_message_id.present? && !message.conversation.is_group?
            reconcile_with_twilio(message)
          else
            mark_outcome_unknown(message, "Provider acceptance could not be confirmed. Verify with the provider before retrying.")
          end
          Broadcasts.thread_updated(message.conversation, message.channel)
        end
      end

      # SendEmailJob creates the EmailLog before calling Postmark and sets
      # sent_at only once Postmark accepted the email, so a log with sent_at
      # (or a failed log) is a confirmed outcome. No log means SendEmailJob has
      # not started yet; a log without sent_at means it died mid-delivery.
      def reconcile_email(message)
        email_log = message.ct_email_log
        if email_log && (email_log.sent_at.present? || email_log.failed?)
          SyncEmailStatus.sync!(message, email_log)
        elsif (message.sending_started_at || message.updated_at) < EMAIL_GIVE_UP_AFTER.ago
          mark_outcome_unknown(message, email_log ? "Email delivery was interrupted; check the email log before retrying." :
            "The email was never handed to the mail provider. Verify before retrying.")
        end
      end

      def mark_outcome_unknown(message, reason)
        message.apply_status!(:failed, error_code: UNKNOWN_OUTCOME, failure_reason: reason)
      end

      def reconcile_with_twilio(message)
        state = Catalyst::OmniChannel::ProviderRegistry.resolve(:twilio).new
          .fetch_message_status(message.provider_message_id)
        status = SyncSmsStatus::TWILIO_TO_MESSAGE_STATUS[state]
        if status.present?
          message.apply_status!(status)
        else
          mark_outcome_unknown(message, "Twilio reported status '#{state}' for the send; verify before retrying.")
        end
      rescue => e
        # Transient lookup errors must not fail the message: `failed` is
        # terminal, so leave it in `sending` for the next sweep to retry.
        Catalyst.report_error(e, message: "Omni message reconciliation failed")
      end

      def requeue_stuck_queued
        Catalyst::Message.outbound.where(status: :queued)
          .where("created_at < ?", STALE_AFTER.ago).find_each do |message|
          SendMessageJob.perform_later(message.id)
        end
      end
    end
  end
end
