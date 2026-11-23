class BridgeCommentSyncJob < ApplicationJob
  queue_as :default

  def perform(comment)
    comment_payload = ::Blueprints::CmApi::CmCommentBlueprint.render_as_hash(comment, view: :with_payload)
    if Catalyst.bridge_platform?
      support_ticket_id = comment.commentable&.platform_ticket_id
      comment.sync_from_bridge("/cm_api/cm_support_tickets/#{support_ticket_id}/sync_comment", comment_payload)
    else
      support_ticket_id = comment.commentable_id
      comment.sync_to_bridge("/cm_api/cm_support_tickets/#{support_ticket_id}/sync_comment", comment_payload)
    end
  end
end
