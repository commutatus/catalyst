module CmAdmin
  class Api::CmSupportTicketsController < ApiController
    skip_before_action :verify_authenticity_token

    def sync_comment
      comment_contract = ::CmApi::Contracts::CmComments::CreateContract.new
      result = comment_contract.call(params.as_json)
      raise "Invalid params - #{result.errors.to_h}" if result.failure?

      comment = CmComments::Create.call(result.to_h)

      if comment.errors.empty?
        render_success(::CmApi::Blueprints::CmCommentBlueprint.render_as_hash(comment))
      else
        render_error(comment.errors.full_messages.join(', '))
      end
    end
  end
end
