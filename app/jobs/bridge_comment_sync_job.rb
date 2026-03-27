class BridgeCommentSyncJob < ApplicationJob
  queue_as :default

  def perform(comment)
    if comment.class.bridge_platform?
      support_ticket_id = comment.commentable&.platform_ticket_id
      comment.sync_from_bridge("/cm_api/cm_support_tickets/#{support_ticket_id}/sync_comment", comment.send(:comment_payload))
    else
      support_ticket_id = comment.commentable_id
      comment.sync_to_bridge("/cm_api/cm_support_tickets/#{support_ticket_id}/sync_comment", comment.send(:comment_payload))
    end
  end
end
