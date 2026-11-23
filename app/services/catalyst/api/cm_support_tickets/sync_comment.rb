module Catalyst::Api
  module CmSupportTickets
    class SyncComment
      def self.call(params)
        new(params).call
      end

      def initialize(params)
        @params = params
      end

      def call
        contract = ::Contracts::CmApi::CmComments::CreateContract.new
        result = contract.call(params.as_json)
        return failure(::Catalyst::Api::ContractErrorFormatter.format_contract_errors(result.errors.to_h)) if result.failure?

        comment = ::Catalyst::Comments::Create.call(result.to_h)
        return failure(comment.errors.full_messages.join(", ")) if comment.errors.any?

        {success: true, record: comment, error: nil, http_status: :ok}
      end

      private

      attr_reader :params

      def failure(error)
        {success: false, record: nil, error:, http_status: :unprocessable_entity}
      end
    end
  end
end
