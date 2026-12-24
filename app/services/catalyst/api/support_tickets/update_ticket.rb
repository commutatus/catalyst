module Catalyst::Api
  module SupportTickets
    class UpdateTicket
      def self.call(id:, platform_status:)
        new(id:, platform_status:).call
      end

      def initialize(id:, platform_status:)
        @id = id
        @platform_status = platform_status
      end

      def call
        return failure("Invalid params", :bad_request) unless ::Catalyst::SupportTicket.platform_statuses.key?(platform_status)

        ticket = ::Catalyst::SupportTicket.find_by(id:)
        return failure("Not found", :not_found) if ticket.blank?

        updated = ticket.update(platform_status:, skip_bridge_sync: true)
        return failure(ticket.errors.full_messages.join(", "), :unprocessable_entity) unless updated

        {success: true, record: ticket, error: nil, http_status: :ok}
      end

      private

      attr_reader :id, :platform_status

      def failure(error, http_status)
        {success: false, record: nil, error:, http_status:}
      end
    end
  end
end
