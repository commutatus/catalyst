module CmAdmin
  module OmniChannel
    # Single authority for ct_message status writes. Provider events can arrive
    # late, duplicated or out of order; outbound transitions are monotonic and
    # older events never overwrite newer confirmed states.
    class StatusTransitionGuard
      RESULT_APPLIED = :applied
      RESULT_DUPLICATE = :duplicate
      RESULT_IGNORED = :ignored

      OUTBOUND_RANKING = {"queued" => 0, "sending" => 1, "sent" => 2, "delivered" => 3, "read" => 4}.freeze
      TERMINAL_STATUSES = %w[failed].freeze
      PRE_DELIVERY_STATUSES = %w[queued sending].freeze

      class << self
        def apply!(message, new_status, occurred_at: nil, error_code: nil, failure_reason: nil)
          new_status = new_status.to_s
          result = nil

          # Row lock + reload inside the transaction: concurrent webhook and
          # job events read the committed status, so an older event can never
          # overwrite a newer confirmed state.
          message.with_lock do
            current = message.status

            if current == new_status
              result = RESULT_DUPLICATE
            elsif transition_ignored?(message, current, new_status)
              result = RESULT_IGNORED
            else
              message.update!(updates_for(new_status, occurred_at, error_code, failure_reason))
              result = RESULT_APPLIED
            end
          end
          result
        end

        private

        def transition_ignored?(message, current, new_status)
          return true if message.inbound?
          return true if TERMINAL_STATUSES.include?(current)
          return true if new_status == "received"
          return true if new_status == "failed" && PRE_DELIVERY_STATUSES.exclude?(current)
          return true if regresses?(current, new_status)

          false
        end

        def regresses?(current, new_status)
          current_rank = OUTBOUND_RANKING[current]
          new_rank = OUTBOUND_RANKING[new_status]
          return false if current_rank.nil? || new_rank.nil?

          new_rank <= current_rank
        end

        def updates_for(new_status, occurred_at, error_code, failure_reason)
          timestamp = occurred_at || Time.current
          updates = {status: new_status}
          case new_status
          when "sent" then updates[:sent_at] = timestamp
          when "delivered" then updates[:delivered_at] = timestamp
          when "read" then updates[:read_at] = timestamp
          when "failed"
            updates[:failed_at] = timestamp
            updates[:error_code] = error_code if error_code.present?
            updates[:failure_reason] = failure_reason if failure_reason.present?
          end
          updates
        end
      end
    end
  end
end
