class BridgeTicketSyncJob < ApplicationJob
  queue_as :default

  def perform(support_ticket)
    support_ticket.sync_to_bridge('/cm_api/cm_support_tickets/sync_ticket', support_ticket.send(:ticket_payload))
  end
end
