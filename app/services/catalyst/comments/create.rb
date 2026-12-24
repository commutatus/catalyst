module Catalyst::Comments
  class Create
    def self.call(input)
      support_ticket = ::Catalyst::SupportTicket.find_by(id: input[:ct_support_ticket_id])
      return if support_ticket.nil?

      comment = support_ticket.comments.new(input.except(:ct_support_ticket_id, :project_key, :ct_bridge_ticket_id))
      comment.skip_bridge_sync = true
      comment.save
      comment
    end
  end
end
