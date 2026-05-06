module CmApi
  class CmSupportTicketsController < ApiController
    skip_before_action :verify_authenticity_token

    # To update ticket status from bridge to application
    def update_ticket
      cm_support_ticket = CmSupportTicket.find_by(id: params[:id])
      return render_error("Invalid params", status: :bad_request) if params[:platform_status].blank?

      if cm_support_ticket.present?
        support_ticket = cm_support_ticket.update(platform_status: params[:platform_status], skip_bridge_sync: true)
        render_success(::Blueprints::CmApi::CmSupportTicketBlueprint.render_as_hash(cm_support_ticket))
      else
        render_error('Not found', status: :not_found)
      end
    end

    def sync_comment
      comment_contract = ::Contracts::CmApi::CmComments::CreateContract.new
      result = comment_contract.call(params.as_json)
      return render_error(format_contract_errors(result.errors.to_h), status: :unprocessable_entity) if result.failure?

      comment = ::CmComments::Create.call(result.to_h)

      if comment.errors.empty?
        render_success(::Blueprints::CmApi::CmCommentBlueprint.render_as_hash(comment, view: :extended))
      else
        render_error(comment.errors.full_messages.join(', '))
      end
    end
  end
end
