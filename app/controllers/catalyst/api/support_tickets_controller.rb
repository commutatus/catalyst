module Catalyst::Api
  class SupportTicketsController < ApiController
    skip_before_action :verify_authenticity_token

    # To update ticket status from bridge to application
    def update_ticket
      result = ::Catalyst::Api::SupportTickets::UpdateTicket.call(id: params[:id], platform_status: params[:platform_status])
      return render_error(result[:error], status: result[:http_status]) unless result[:success]

      render_success(::Catalyst::Api::SupportTicketBlueprint.render_as_hash(result[:record]))
    end

    def sync_comment
      result = ::Catalyst::Api::SupportTickets::SyncComment.call(params)
      return render_error(result[:error], status: result[:http_status]) unless result[:success]

      render_success(::Catalyst::Api::CommentBlueprint.render_as_hash(result[:record], view: :extended))
    end
  end
end
