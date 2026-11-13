module CmAdmin
  module OmniChannel
    # Single authority for cm_message status writes. Provider events can arrive
    # late, duplicated or out of order; outbound transitions are monotonic and
    # older events never overwrite newer confirmed states.
    class StatusTransitionGuard
      RESULT_APPLIED = :applied
      RESULT_DUPLICATE = :duplicate
      RESULT_IGNORED = :ignored

      OUTBOUND_RANKING = {"queued" => 0, "sent" => 1, "delivered" => 2, "read" => 3}.freeze
      TERMINAL_STATUSES = %w[failed].freeze
      PRE_DELIVERY_STATUSES = %w[queued sent].freeze

      class << self
        def apply!(message, new_status, occurred_at: nil, error_code: nil, failure_reason: nil)
          new_status = new_status.to_s
          current = message.status

          return RESULT_DUPLICATE if current == new_status
          return RESULT_IGNORED if message.inbound?
          return RESULT_IGNORED if TERMINAL_STATUSES.include?(current)
          return RESULT_IGNORED if new_status == "received"
          return RESULT_IGNORED if new_status == "failed" && PRE_DELIVERY_STATUSES.exclude?(current)
          return RESULT_IGNORED if regresses?(current, new_status)

          message.update!(updates_for(new_status, occurred_at, error_code, failure_reason))
          RESULT_APPLIED
        end

        private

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
