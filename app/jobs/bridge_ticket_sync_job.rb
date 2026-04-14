class BridgeTicketSyncJob < ApplicationJob
  queue_as :default

  def perform(support_ticket)
    ticket_payload = ::Blueprints::CmApi::CmSupportTicketBlueprint.render_as_hash(support_ticket, view: :with_payload)
    support_ticket.sync_to_bridge('/cm_api/cm_support_tickets/sync_ticket', ticket_payload)
  end
end
