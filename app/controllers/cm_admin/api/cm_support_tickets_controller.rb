module CmAdmin
  class Api::CmSupportTicketsController < ApplicationController
    skip_before_action :verify_authenticity_token
    skip_before_action :authenticate_user!

    def sync_comment
      raise "Invalid project key" if params[:project_key] != Rails.application.credentials.dig(:bridge, :project_key)

      cm_support_ticket = ::CmSupportTicket.find_by(id: cm_comment_params[:cm_support_ticket_id])
      raise "Invalid Support ticket ID - #{cm_comment_params[:cm_support_ticket_id]}" if cm_support_ticket.blank?

      comment = cm_support_ticket.comments.new(
        content: cm_comment_params[:content],
        created_by_name: cm_comment_params[:created_by_name],
        created_by_email: cm_comment_params[:created_by_email]
      )
      comment.skip_bridge_sync = true
      comment.save!
    end

    private

    def cm_comment_params
      params.require(:cm_comment).permit(
        :id,
        :content,
        :cm_support_ticket_id,
        :created_by_id,
        :created_by_name,
        :created_by_email
      )
    end
  end
end
