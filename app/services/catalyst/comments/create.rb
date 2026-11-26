module Catalyst::Comments
  class Create
    def self.call(input)
      support_ticket = ::Catalyst::SupportTicket.find_by(id: input[:cm_support_ticket_id])
      comment = support_ticket.comments.new(input.except(:cm_support_ticket_id, :project_key, :cm_bridge_ticket_id))
      comment.skip_bridge_sync = true
      comment.save
      comment
    end
  end
end
