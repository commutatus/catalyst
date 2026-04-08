module CmApi
  class CmSupportTicketsController < ApiController
    skip_before_action :verify_authenticity_token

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
