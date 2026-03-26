module CmAdmin
  class Api::CmSupportTicketsController < ApplicationController
    skip_before_action :verify_authenticity_token
    skip_before_action :authenticate_user!

    def sync_comment
      comment_contract = ::CmApi::Contracts::CmComments::CreateContract.new
      result = comment_contract.call(params.as_json)
      raise "Invalid params - #{result.errors.to_h}" if result.failure?

      cm_support_ticket = ::CmSupportTicket.find_by(id: result[:cm_support_ticket_id])
      raise "Invalid Support ticket ID - #{result[:cm_support_ticket_id]}" if cm_support_ticket.blank?

      comment = cm_support_ticket.comments.new(
        content: result[:content],
        created_by_name: result[:created_by_name],
        created_by_email: result[:created_by_email]
      )
      comment.skip_bridge_sync = true
      comment.save!

      render json: { success: true }
    end
  end
end
