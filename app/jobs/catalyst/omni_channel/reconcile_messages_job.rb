module Catalyst
  module OmniChannel
    # Sweeps outbound messages whose send outcome is unknown or lost:
    # - sending: the provider may or may not have accepted the message, so it
    #   is never resent. Twilio sends are reconciled against the provider by
    #   SID; everything else is marked failed for manual retry.
    # - queued: the provider was never called (the claim never happened), so
    #   re-enqueueing is safe.
    # Schedule with sidekiq-cron (e.g. every 10 minutes) in the host app.
    class ReconcileMessagesJob < ApplicationJob
      queue_as :default

      STALE_AFTER = 15.minutes

      def perform
        reconcile_uncertain_sends
        requeue_stuck_queued
      end

      private

      def reconcile_uncertain_sends
        Catalyst::Message.outbound.where(status: :sending)
          .where("COALESCE(sending_started_at, updated_at) < ?", STALE_AFTER.ago).find_each do |message|
          if message.provider == "twilio" && message.provider_message_id.present? && !message.conversation.is_group?
            reconcile_with_twilio(message)
          else
            message.apply_status!(:failed, error_code: "SendOutcomeUnknown",
              failure_reason: "Provider acceptance could not be confirmed. Verify with the provider before retrying.")
          end
          Broadcasts.thread_updated(message.conversation, message.channel)
        end
      end

      def reconcile_with_twilio(message)
        state = Catalyst::OmniChannel::ProviderRegistry.resolve(:twilio).new
          .fetch_message_status(message.provider_message_id)
        status = SyncSmsStatus::TWILIO_TO_MESSAGE_STATUS[state]
        if status.present?
          message.apply_status!(status)
        else
          message.apply_status!(:failed, error_code: "SendOutcomeUnknown",
            failure_reason: "Twilio reported status '#{state}' for the send; verify before retrying.")
        end
      rescue => e
        # Transient lookup errors must not fail the message: `failed` is
        # terminal, so leave it in `sending` for the next sweep to retry.
        Catalyst.report_error(e, message: "Omni message reconciliation failed") if defined?(Catalyst.report_error)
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
