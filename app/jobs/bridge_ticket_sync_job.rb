class BridgeTicketSyncJob < ApplicationJob
  queue_as :default

  def perform(support_ticket)
    if Catalyst.bridge_platform?
      support_ticket.sync_from_bridge("/ct_api/ct_support_tickets/#{support_ticket.platform_ticket_id}/update_ticket",
        {platform_status: support_ticket.platform_status, skip_bridge_sync: true})
    else
      ticket_payload = ::Catalyst::Api::SupportTicketBlueprint.render_as_hash(support_ticket, view: :with_payload)
      support_ticket.sync_to_bridge("/ct_api/ct_support_tickets/sync_ticket", ticket_payload)
    end
  end
end
