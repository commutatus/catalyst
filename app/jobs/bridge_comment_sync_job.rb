class BridgeCommentSyncJob < ApplicationJob
  queue_as :default

  def perform(comment)
    support_ticket_id = comment.class.bridge_platform? ? comment.commentable&.platform_ticket_id : comment.commentable_id

    if comment.class.bridge_platform?
      comment.sync_from_bridge("/api/cm_support_tickets/#{support_ticket_id}/sync_comment", comment.send(:comment_payload))
    else
      comment.sync_to_bridge("/api/cm_support_tickets/#{support_ticket_id}/sync_comment", comment.send(:comment_payload))
    end
  end
end
